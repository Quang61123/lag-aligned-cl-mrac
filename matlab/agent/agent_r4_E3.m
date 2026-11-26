function agent_r4_E3(stage, nw)
%AGENT_R4_E3  E3: uniform guard for INDI, L1, GEO-DOB and INDI-RPM.
%   build1 : guard runs (K = 10 lowest-J admissible seed-1 candidates x seeds 4001-4020, S7),
%            INDI-RPM grid (INDI grid with measured rotor speeds; S2, S3, S4, S7, seed 1),
%            LQR S7 on validation seeds 5001-5100
%   select1: E3_guard_select.csv, E3_rpm_grid.csv, E3_rpm_select.csv
%   build2 : validation 5001-5100 and S1-S10 of the three guarded comparators; INDI-RPM guard runs
%   select2: INDI-RPM guarded selection
%   build3 : INDI-RPM validation and S1-S10
%   final  : E3_validation_summary.csv, E3_benchmark.csv
g = load('gains.mat','P'); P = g.P; z = load('agent_grids.mat','T','F'); T = z.T; F = z.F; e = load('extended_controllers.mat','CC'); LQR = e.CC(1);
K = 10; opt = struct('saveWc', false); fams = {'INDI','L1','GEO-DOB'};
mkjob = @(tag, C, sc, sd) struct('id',0,'tag',tag,'P',P,'C',harm(C),'S',scenario_def(sc),'seed',sd,'opt',opt);
switch stage
case 'build1'
    jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{});
    for f = 1:3
        [C, idx] = topk(T, F, fams{f}, K, P.budget);
        for c = 1:numel(C), for sd = 4001:4020, jobs(end+1) = mkjob(sprintf('guard|%s|%d|%d', fams{f}, idx(c), sd), C(c), 7, sd); end, end %#ok<AGROW>
    end
    fi = find(strcmp({F.name}, 'INDI'));
    for i = 1:size(F(fi).cfg, 1), for sc = [2 3 4 7]
        C = agent_apply_cfg(F(fi).C, F(fi).kind, F(fi).cfg(i,:)); C.indi_rpm = 1; C.name = 'INDI-RPM';
        jobs(end+1) = mkjob(sprintf('rpmgrid|INDI-RPM|%d|%d', i, sc), C, sc, 1); %#ok<AGROW>
    end, end
    for sd = 5001:5100, jobs(end+1) = mkjob(sprintf('val|LQR|0|%d', sd), LQR, 7, sd); end
    save_jobs('E3a_jobs.mat', jobs);
case 'select1'
    R = load_res('E3a_jobs.mat', nw); rows = {};
    for f = 1:3
        q = R(strcmp(R.part,'guard') & strcmp(R.cfg, fams{f}), :); ids = unique(q.idx);
        for i = ids'
            w = q(q.idx == i, :); assert(height(w) == 20);
            b = max(max(w.DW), mean(w.DW) + 3*std(w.DW)); J = T.J_mm(strcmp(T.Family, fams{f}) & T.Idx == i);
            rows(end+1,:) = {fams{f}, i, T.Cfg{strcmp(T.Family, fams{f}) & T.Idx == i}, J, b, all(w.Completed), all(w.Completed) && b <= P.budget}; %#ok<AGROW>
        end
    end
    Gs = cell2table(rows, 'VariableNames', {'Family','Idx','Cfg','J_mm','GuardBound','AllCompleted','GuardPass'});
    writetable(Gs, 'E3_guard_candidates.csv');
    % INDI-RPM grid summary and seed-1 selection
    q = R(strcmp(R.part,'rpmgrid'), :); ids = unique(q.idx); rr = {};
    fi = find(strcmp({F.name}, 'INDI'));
    for i = ids'
        w = q(q.idx == i, :); d = w(ismember(w.sc, [2 3 4]), :); s7 = w(w.sc == 7, :);
        J = mean(d.RMSE5_mm); if ~all(d.Completed) || any(d.RMSE5_mm > 10000), J = inf; end
        rr(end+1,:) = {'INDI-RPM', i, mat2str(F(fi).cfg(i,:)), J, s7.DW, s7.Completed, mean(d.DW)}; %#ok<AGROW>
    end
    Rg = cell2table(rr, 'VariableNames', {'Family','Idx','Cfg','J_mm','DW7','S7Completed','DWflight'}); writetable(Rg, 'E3_rpm_grid.csv');
case 'build2'
    Gs = readtable('E3_guard_candidates.csv'); Rg = readtable('E3_rpm_grid.csv'); jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{});
    for f = 1:3
        q = Gs(strcmp(Gs.Family, fams{f}) & Gs.GuardPass, :); if isempty(q), continue; end
        [~, j] = min(q.J_mm); C = cfgC(F, fams{f}, q.Idx(j));
        for sd = 5001:5100, jobs(end+1) = mkjob(sprintf('val|%s|%d|%d', fams{f}, q.Idx(j), sd), C, 7, sd); end %#ok<AGROW>
        for sc = 1:10, jobs(end+1) = mkjob(sprintf('bench|%s|%d|%d', fams{f}, q.Idx(j), sc), C, sc, 1); end %#ok<AGROW>
    end
    Rg.adm = Rg.S7Completed & Rg.DW7 <= P.budget & isfinite(Rg.J_mm); q = sortrows(Rg(Rg.adm, :), 'J_mm'); q = q(1:min(K, height(q)), :);
    for c = 1:height(q)
        C = cfgC(F, 'INDI', q.Idx(c)); C.indi_rpm = 1; C.name = 'INDI-RPM';
        for sd = 4001:4020, jobs(end+1) = mkjob(sprintf('guard|INDI-RPM|%d|%d', q.Idx(c), sd), C, 7, sd); end %#ok<AGROW>
    end
    save_jobs('E3b_jobs.mat', jobs);
case 'select2'
    R = load_res('E3b_jobs.mat', nw); Rg = readtable('E3_rpm_grid.csv'); q = R(strcmp(R.part,'guard'), :); rows = {};
    for i = unique(q.idx)'
        w = q(q.idx == i, :); b = max(max(w.DW), mean(w.DW) + 3*std(w.DW)); J = Rg.J_mm(Rg.Idx == i);
        rows(end+1,:) = {'INDI-RPM', i, Rg.Cfg{Rg.Idx == i}, J, b, all(w.Completed), all(w.Completed) && b <= P.budget}; %#ok<AGROW>
    end
    Gs = readtable('E3_guard_candidates.csv'); Gs = [Gs; cell2table(rows, 'VariableNames', Gs.Properties.VariableNames)]; writetable(Gs, 'E3_guard_candidates.csv');
    writetable(R, 'E3b_raw.csv');
case 'build3'
    Gs = readtable('E3_guard_candidates.csv'); q = Gs(strcmp(Gs.Family, 'INDI-RPM') & Gs.GuardPass, :); jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{});
    if ~isempty(q)
        [~, j] = min(q.J_mm); C = cfgC(F, 'INDI', q.Idx(j)); C.indi_rpm = 1; C.name = 'INDI-RPM';
        for sd = 5001:5100, jobs(end+1) = mkjob(sprintf('val|INDI-RPM|%d|%d', q.Idx(j), sd), C, 7, sd); end %#ok<AGROW>
        for sc = 1:10, jobs(end+1) = mkjob(sprintf('bench|INDI-RPM|%d|%d', q.Idx(j), sc), C, sc, 1); end %#ok<AGROW>
    end
    save_jobs('E3c_jobs.mat', jobs);
case 'final'
    R = [load_res('E3a_jobs.mat', nw); load_res('E3b_jobs.mat', nw)];
    if isfile('E3c_jobs.mat'), R = [R; load_res('E3c_jobs.mat', nw)]; end
    writetable(R, 'E3_raw_all.csv');
    L = R(strcmp(R.part,'val') & strcmp(R.cfg,'LQR'), :); L = sortrows(L, 'seed'); rows = {};
    for nm = {'INDI','L1','GEO-DOB','INDI-RPM'}
        q = sortrows(R(strcmp(R.part,'val') & strcmp(R.cfg, nm{1}), :), 'seed'); if isempty(q), continue; end
        pass = q.Completed & q.DW <= P.budget; [~, ci] = cpci(sum(pass), height(q));
        rows(end+1,:) = {nm{1}, q.idx(1), height(q), sum(pass), 100*ci(1), 100*ci(2), median(q.DW), pct(q.DW,95), sum(q.DW <= 1.05*L.DW), median(q.DW./L.DW)}; %#ok<AGROW>
    end
    V = cell2table(rows, 'VariableNames', {'Profile','Idx','N','PassCount','CIlo','CIhi','MedianDW7','P95DW7','PairedLQRPass','MedianPairedRatio'}); writetable(V, 'E3_validation_summary.csv'); disp(V);
    B = R(strcmp(R.part,'bench'), {'cfg','idx','sc','RMSE5_mm','DW','TV','Completed'}); B.AccuracyOK = B.Completed & B.RMSE5_mm <= 10000;
    B.Properties.VariableNames(1:3) = {'Controller','Idx','Scenario'}; writetable(B, 'E3_benchmark.csv');
end
end

function C = harm(C)
f = {'indi_po','indi_pi','l1_as','l1_wo','l1_wi','l1_scale','indi_rpm','tau_lp'};
for k = 1:numel(f), if ~isfield(C, f{k}), C.(f{k}) = NaN; end, end
if isnan(C.indi_rpm), C.indi_rpm = 0; end
C = orderfields(C);
end

function C = cfgC(F, name, idx)
f = find(strcmp({F.name}, name)); C = agent_apply_cfg(F(f).C, F(f).kind, F(f).cfg(idx,:)); C.name = name;
end

function [C, idx] = topk(T, F, name, K, budget)
q = T(strcmp(T.Family, name) & T.S7Completed & T.DW7 <= budget & isfinite(T.J_mm), :); q = sortrows(q, 'J_mm');
q = q(1:min(K, height(q)), :); idx = q.Idx; C = [];
for i = 1:height(q), c = harm(cfgC(F, name, q.Idx(i))); if isempty(C), C = c; else, C(end+1) = c; end, end %#ok<AGROW>
end

function save_jobs(file, jobs)
for k = 1:numel(jobs), jobs(k).id = k; end
save(file, 'jobs'); fprintf('%s: %d jobs\n', file, numel(jobs));
end

function R = load_res(file, nw)
R = agent_r4_qcollect(fullfile(pwd, file)); z = load(file, 'jobs'); tags = {z.jobs.tag}'; R.tag = tags(R.id);
p = split(R.tag, '|'); R.part = p(:,1); R.cfg = p(:,2); R.idx = str2double(p(:,3)); R.x = str2double(p(:,4));
R.sc = nan(height(R),1); R.seed = nan(height(R),1);
for k = 1:height(R), J = z.jobs(R.id(k)); R.sc(k) = J.S.id; R.seed(k) = J.seed; end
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
