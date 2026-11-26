function agent_r4_R5(stage)
%AGENT_R4_R5  Additional runs (E6 target filtering, E7 noise seeds, CL-LPF S7):
%   E6 symmetric target filtering (CL-att, tau_f in {70,100,150,200} ms, 11 gains, S2/S3/S4/S7, seed 1;
%      cross-check tau_f = 50 ms at gamma_o 160 and 2560),
%   E7 multi-seed evaluation (11 E4 profiles, S5/S8/S9/S10, noise seeds 6001-6010),
%   E2 addendum (CL-LPF G, S7 seed 1, full-rate commands).
%   build : R5_jobs.mat;  export : R5_raw.csv, E2_Wc_CLLPF_G.csv
g = load('gains.mat','P'); P = g.P; e = load('extended_controllers.mat','CC'); CC = e.CC;
s = load('guard_selected_controllers.mat','selected'); z = load('agent_grids.mat','F'); F = z.F;
by = @(n) CC(strcmp({CC.name}, n)); G = [5 10 20 40 80 160 320 640 1280 2560 5120];
base = @(C) setfield(setfield(setfield(setfield(C,'kco',0.25),'kci',0.25),'lam',2),'lo',0); %#ok<SFLD>
mk = @(C,go) setfield(setfield(base(C),'go',go),'gi',10*go); %#ok<SFLD>
opt = struct('saveWc', false);
switch stage
case 'build'
    jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{});
    add = @(tag,C,sc,sd,o) struct('id',0,'tag',tag,'P',P,'C',C,'S',scenario_def(sc),'seed',sd,'opt',o);
    for tfl = [0.07 0.10 0.15 0.20], for go = G, for sc = [2 3 4 7]
        C = mk(by('PRED-none'), go); C.tauf = tfl; C.name = 'CL-att-sym';
        jobs(end+1) = add(sprintf('E6|%g|%g|%d', 1000*tfl, go, sc), C, sc, 1, opt); %#ok<AGROW>
    end, end, end
    for go = [160 2560], for sc = [2 3 4 7]
        C = mk(by('PRED-none'), go); jobs(end+1) = add(sprintf('E6|50|%g|%d', go, sc), C, sc, 1, opt); %#ok<AGROW>
    end, end
    [names, Cs] = profiles(P, CC, s, F, by);
    for c = 1:numel(Cs), for sc = [5 8 9 10], for sd = 6001:6010
        jobs(end+1) = add(sprintf('E7|%s|%d|%d', names{c}, sc, sd), Cs{c}, sc, sd, opt); %#ok<AGROW>
    end, end, end
    c = find(strcmp(names, 'CL-LPF G')); jobs(end+1) = add('E2|CL-LPF G|7|1', Cs{c}, 7, 1, struct('saveWc', true));
    for k = 1:numel(jobs), jobs(k).id = k; end
    save('R5_jobs.mat', 'jobs'); fprintf('R5 jobs %d\n', numel(jobs));
case 'export'
    [R, ~, res] = agent_r4_qcollect(fullfile(pwd,'R5_jobs.mat')); z = load('R5_jobs.mat','jobs'); tags = {z.jobs.tag}'; R.tag = tags(R.id);
    p = split(R.tag, '|'); R.part = p(:,1); R.cfg = p(:,2); R.x = str2double(p(:,3)); R.y = str2double(p(:,4));
    writetable(R, 'R5_raw.csv'); fprintf('R5 rows %d\n', height(R));
    for k = 1:numel(res), if ~isempty(res{k}.Wc_full), writematrix(res{k}.Wc_full, 'E2_Wc_CLLPF_G.csv'); end, end
end
end

function [names, Cs] = profiles(P, CC, s, F, by)
names = {'LQR','MRAC','NN-MRAC','CL-att G','CL-Inner G','CL-Both G'}; Cs = {CC(1), by('MRAC'), by('NN-MRAC'), s.selected(1), s.selected(3), s.selected(4)};
if isfile('E1g_guard.csv')
    Gt = readtable('E1g_guard.csv'); q = Gt(tf(Gt.GuardPass), :);
    if ~isempty(q)
        e = load('extended_controllers.mat','CC'); C = e.CC(strcmp({e.CC.name}, 'PRED-both'));
        C.kco = 0.25; C.kci = 0.25; C.lam = 2; C.lo = 0; C.go = max(q.gamma_o); C.gi = 10*C.go; C.motmod = 2; C.tau_lp = q.tau_ms(1)/1000; C.name = 'CL-LPF G';
        names{end+1} = 'CL-LPF G'; Cs{end+1} = C;
    end
end
Gs = readtable('E3_guard_candidates.csv');
for nm = {'GEO-DOB','INDI','INDI-RPM','L1'}
    q = Gs(strcmp(Gs.Family, nm{1}) & tf(Gs.GuardPass), :); if isempty(q), continue; end
    [~, j] = min(q.J_mm); fam = nm{1}; if strcmp(fam, 'INDI-RPM'), fam = 'INDI'; end
    f = find(strcmp({F.name}, fam)); C = agent_apply_cfg(F(f).C, F(f).kind, F(f).cfg(q.Idx(j),:)); C.name = [nm{1} ' G'];
    if strcmp(nm{1}, 'INDI-RPM'), C.indi_rpm = 1; end
    names{end+1} = [nm{1} ' G']; Cs{end+1} = C; %#ok<AGROW>
end
end

function b = tf(x)
if iscell(x), b = strcmpi(x, 'true') | strcmp(x, '1'); else, b = logical(x); end
end
