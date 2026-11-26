function agent_r4_E1(stage, nw)
%AGENT_R4_E1  E1: lag bias versus target filtering.
%   stage 'build'  : writes E1_jobs.mat (E1a, E1b, E1c, references)
%   stage 'guard'  : after 'analyze', writes E1g_jobs.mat (CL-LPF guard + validation + S1-S10)
%   stage 'analyze': writes E1a.csv, E1b_grid.csv, E1c.csv, E1_selection.csv
%   stage 'analyze_guard': writes E1g_guard.csv, E1g_validation.csv, E1g_benchmark.csv
g = load('gains.mat','P'); P = g.P; e = load('extended_controllers.mat','CC'); CC = e.CC;
by = @(n) CC(strcmp({CC.name}, n)); G = [5 10 20 40 80 160 320 640 1280 2560 5120];
base = @(C) setfield(setfield(setfield(setfield(C,'kco',0.25),'kci',0.25),'lam',2),'lo',0); %#ok<SFLD>
mk = @(C,go) setfield(setfield(base(C),'go',go),'gi',10*go); %#ok<SFLD>
opt = struct('saveWc', false);
switch stage
case 'build'
    jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{});
    add = @(tag,Pn,C,sc) struct('id',0,'tag',tag,'P',Pn,'C',C,'S',scenario_def(sc),'seed',1,'opt',opt);
    % E1a
    cfgs = {'CL-att','PRED-none'; 'CL-Inner','PRED-inner'; 'CL-Both','PRED-both'; 'CL-Both-matched','PRED-both'};
    for tm = [0.02 0.06 0.10], for c = 1:4, for go = [160 640 2560], for sc = [2 3 4]
        Pn = P; Pn.tau_m = tm; if c == 4, Pn.tau_m0 = tm; end
        C = mk(by(cfgs{c,2}), go); C.name = cfgs{c,1};
        jobs(end+1) = add(sprintf('E1a|%s|%g|%g|%d', cfgs{c,1}, 1000*tm, go, sc), Pn, C, sc); %#ok<AGROW>
    end, end, end, end
    % E1b CL-LPF grid and same-machine references
    for tl = [0.005 0.010 0.020 0.040 0.060 0.080], for go = G, for sc = [2 3 4 7]
        C = mk(by('PRED-both'), go); C.motmod = 2; C.tau_lp = tl; C.name = 'CL-LPF';
        jobs(end+1) = add(sprintf('E1b|CL-LPF|%g|%g|%d', 1000*tl, go, sc), P, C, sc); %#ok<AGROW>
    end, end, end
    for nm = {'PRED-both'}, for go = [1280 2560], for sc = [2 3 4 7]   % same-machine cross-check of archived grid values
        C = mk(by(nm{1}), go); jobs(end+1) = add(sprintf('E1b|%s|0|%g|%d', nm{1}, go, sc), P, C, sc); %#ok<AGROW>
    end, end, end
    jobs(end+1) = add('E1b|LQR|0|0|7', P, CC(1), 7);
    % E1c slow plant
    for tm0 = [0.04 0.05 0.06], for go = G, for sc = [2 3 4 7]   % 20, 30, 80 ms reuse archived filter_ablation.csv; 40, 60 ms recomputed as cross-check
        Pn = P; Pn.tau_m = 0.06; Pn.tau_m0 = tm0; C = mk(by('PRED-both'), go);
        jobs(end+1) = add(sprintf('E1c|CL-Both|%g|%g|%d', 1000*tm0, go, sc), Pn, C, sc); %#ok<AGROW>
    end, end, end
    Pn = P; Pn.tau_m = 0.06; jobs(end+1) = add('E1c|LQR|0|0|7', Pn, CC(1), 7);
    for k = 1:numel(jobs), jobs(k).id = k; end
    save('E1_jobs.mat', 'jobs'); fprintf('E1 jobs: %d\n', numel(jobs));
case 'analyze'
    T = agent_r4_collect(fullfile(pwd,'E1_jobs.mat'), nw);
    z = load('E1_jobs.mat'); tags = {z.jobs.tag}'; T.tag = tags(T.id);
    p = split(T.tag, '|'); T.part = p(:,1); T.cfg = p(:,2); T.tau = str2double(p(:,3)); T.go = str2double(p(:,4)); T.sc = str2double(p(:,5));
    writetable(T, 'E1_raw.csv');
    % E1a summary
    a = T(strcmp(T.part,'E1a'),:); [gk, cfg, tau, go] = findgroups(a.cfg, a.tau, a.go);
    J = splitapply(@(r,c) mean(r) + 0*all(c), a.RMSE5_mm, a.Completed, gk); ok = splitapply(@all, a.Completed, gk);
    J(~ok) = inf;
    d4 = splitapply(@(x,s) x(s==4), a.DHATP, a.sc, gk); dm = splitapply(@mean, a.DHATP, gk);
    lo4 = splitapply(@(x,s) x(s==4), a.dlag_o, a.sc, gk); li4 = splitapply(@(x,s) x(s==4), a.dlag_i, a.sc, gk);
    lom = splitapply(@mean, a.dlag_o, gk); lim = splitapply(@mean, a.dlag_i, gk);
    E1a = table(cfg, tau, go, J, d4, dm, lo4, li4, lom, lim, 'VariableNames', {'Config','tau_m_ms','gamma_o','J_mm','DHATP_S4','DHATP_mean','dlag_o_S4','dlag_i_S4','dlag_o_mean','dlag_i_mean'});
    writetable(sortrows(E1a, {'tau_m_ms','gamma_o','Config'}), 'E1a.csv');
    % E1b/E1c grids
    gridsum('E1b', T, 'E1b_grid.csv'); gridsum('E1c', T, 'E1c_grid.csv');
    disp(E1a);
case 'guard'
    S = readtable('E1_selection.csv'); r = S(strcmp(S.Case,'CL-LPF') & S.Budget == 1.05, :);
    tl = r.tau_ms/1000; go = r.gamma_o;
    jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{}); S7 = scenario_def(7);
    for gg = [go/4 go/2 go], for sd = 4001:4020
        C = mk(by('PRED-both'), gg); C.motmod = 2; C.tau_lp = tl; C.name = 'CL-LPF';
        jobs(end+1) = struct('id',0,'tag',sprintf('guard|%g|%d',gg,sd),'P',P,'C',C,'S',S7,'seed',sd,'opt',opt); %#ok<AGROW>
    end, end
    for k = 1:numel(jobs), jobs(k).id = k; end   % result ids follow job order
    save('E1g_jobs.mat','jobs'); fprintf('guard jobs %d (validation built after selection)\n', numel(jobs));
case 'gselect'
    % Guard rule (same as composite profiles): largest candidate gain whose guard bound
    % max(max DW, mean + 3 sd) over seeds 4001-4020 does not exceed the budget.
    R = agent_r4_qcollect(fullfile(pwd,'E1g_jobs.mat')); z = load('E1g_jobs.mat'); tags = {z.jobs.tag}'; R.tag = tags(R.id);
    p = split(R.tag, '|'); R.go = str2double(p(:,2)); R.seed = str2double(p(:,3)); writetable(R, 'E1g_guard_raw.csv');
    S = readtable('E1_selection.csv'); r = S(strcmp(S.Case,'CL-LPF') & S.Budget == 1.05, :); tl = r.tau_ms/1000;
    gs = unique(R.go); rows = {};
    for k = 1:numel(gs)
        w = R(R.go == gs(k), :); b = max(max(w.DW), mean(w.DW) + 3*std(w.DW));
        rows(end+1,:) = {r.tau_ms, gs(k), height(w), b, all(w.Completed), all(w.Completed) && b <= P.budget}; %#ok<AGROW>
    end
    Gt = cell2table(rows, 'VariableNames', {'tau_ms','gamma_o','N','GuardBound','AllCompleted','GuardPass'}); writetable(Gt, 'E1g_guard.csv'); disp(Gt);
    q = Gt(Gt.GuardPass, :); jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{});
    if ~isempty(q)
        gg = max(q.gamma_o); C = mk(by('PRED-both'), gg); C.motmod = 2; C.tau_lp = tl; C.name = 'CL-LPF';
        for sd = 5001:5100, jobs(end+1) = struct('id',0,'tag',sprintf('val|%g|%d',gg,sd),'P',P,'C',C,'S',scenario_def(7),'seed',sd,'opt',opt); end %#ok<AGROW>
        for sc = 1:10, jobs(end+1) = struct('id',0,'tag',sprintf('bench|%g|%d',gg,sc),'P',P,'C',C,'S',scenario_def(sc),'seed',1,'opt',opt); end %#ok<AGROW>
    end
    for k = 1:numel(jobs), jobs(k).id = k; end
    save('E1v_jobs.mat','jobs'); fprintf('E1v jobs %d\n', numel(jobs));
case 'final'
    % validation summary (paired with LQR S7 on 5001-5100 from E3a) and S1-S10 benchmark of CL-LPF G
    R = agent_r4_qcollect(fullfile(pwd,'E1v_jobs.mat')); z = load('E1v_jobs.mat'); tags = {z.jobs.tag}'; R.tag = tags(R.id);
    p = split(R.tag, '|'); R.part = p(:,1); R.go = str2double(p(:,2)); R.x = str2double(p(:,3));
    L = readtable('E3_raw_all.csv'); L = sortrows(L(strcmp(L.part,'val') & strcmp(L.cfg,'LQR'), :), 'seed');
    v = sortrows(R(strcmp(R.part,'val'), :), 'x'); assert(isequal(v.x, L.seed));
    pass = v.Completed & v.DW <= P.budget; [~, ci] = cpci(sum(pass), height(v));
    V = table(v.go(1), height(v), sum(pass), 100*ci(1), 100*ci(2), median(v.DW), pct(v.DW,95), sum(v.DW <= 1.05*L.DW), median(v.DW./L.DW), ...
        'VariableNames', {'gamma_o','N','PassCount','CIlo','CIhi','MedianDW7','P95DW7','PairedLQRPass','MedianPairedRatio'});
    writetable(V, 'E1g_validation.csv'); disp(V);
    B = R(strcmp(R.part,'bench'), {'go','x','RMSE5_mm','DW','TV','Completed'}); B.Properties.VariableNames(1:2) = {'gamma_o','Scenario'};
    writetable(sortrows(B,'Scenario'), 'E1g_benchmark.csv'); disp(B);
otherwise, error('unknown stage');
end
end

function gridsum(part, T, file)
b = T(strcmp(T.part, part), :); [gk, cfg, tau, go] = findgroups(b.cfg, b.tau, b.go);
n = splitapply(@numel, b.RMSE5_mm, gk);
J = nan(max(gk),1); DW7 = J; DWf = J; c7 = false(size(J)); TV7 = J; R2 = J; R3 = J; R4 = J;
for k = 1:max(gk)
    q = b(gk == k, :);
    if any(q.sc == 7), DW7(k) = q.DW(q.sc == 7); c7(k) = q.Completed(q.sc == 7); TV7(k) = q.TV(q.sc == 7); end
    d = q(ismember(q.sc, [2 3 4]), :);
    if height(d) == 3
        J(k) = mean(d.RMSE5_mm); if ~all(d.Completed) || any(d.RMSE5_mm > 10000), J(k) = inf; end
        DWf(k) = mean(d.DW); R2(k) = d.RMSE5_mm(d.sc==2); R3(k) = d.RMSE5_mm(d.sc==3); R4(k) = d.RMSE5_mm(d.sc==4);
    end
end
X = table(cfg, tau, go, n, J, DW7, c7, DWf, TV7, R2, R3, R4, 'VariableNames', {'Config','tau_ms','gamma_o','Runs','J_mm','DW7','S7Completed','DWflight','TV7','RMSE2_mm','RMSE3_mm','RMSE4_mm'});
writetable(X, file);
end

function [p, ci] = cpci(x, n)
% exact Clopper-Pearson 95% interval (base MATLAB, no Statistics Toolbox)
p = x/n; if x == 0, lo = 0; else, lo = betaincinv(0.025, x, n-x+1); end
if x == n, hi = 1; else, hi = betaincinv(0.975, x+1, n-x); end
ci = [lo hi];
end

function v = pct(x, p)
% MATLAB prctile convention (midpoint rule, linear interpolation, clamped), no Statistics Toolbox
x = sort(x(:)); n = numel(x); pos = min(max(p/100*n + 0.5, 1), n); lo = floor(pos); hi = min(lo+1, n); f = pos - lo;
v = x(lo) + f*(x(hi) - x(lo));
end
