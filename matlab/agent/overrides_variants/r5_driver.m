function r5_driver(root, NW, Wres)
%R5_DRIVER  Measurement-path variant (B2) and INDI-2nd (B4) runs, three stages with fixed selection rules.
%   root: repository root. Workspace: agent_r4_setup + agent/overrides_variants (agent_r4_sim.m with opt.nv, indi_step.m with indi_ord).
old = pwd; c0 = onCleanup(@() cd(old));
if nargin > 2                                   % resume at stage 3 in an existing workspace
    W = Wres; cd(W); diary(fullfile(W,'r5.log')); fprintf('R5 RESUME stage 3 %s\n', char(datetime('now')));
    D = r5_defs(); z = load('R5_guard.mat','G'); G = z.G;
    OUT = fullfile(root,'results','followup_b'); if ~isfolder(OUT), mkdir(OUT); end
    jobs = r5_stage3(G, D); save('R5S3_jobs.mat', 'jobs'); fprintf('S3 jobs %d\n', numel(jobs));
    queue_run(fullfile(W,'R5S3_jobs.mat'), NW); T3 = r5_collect('R5S3_jobs.mat'); writetable(T3, 'R5_stage3.csv');
    f = {'R5_stage1.csv','R5_seed1_selection.csv','R5_stage2.csv','R5_guard_selection.csv','R5_stage3.csv','R5_E4_draws.csv','r5.log'};
    fprintf('R5 COMPLETE %s\n', char(datetime('now'))); diary off;
    for k = 1:numel(f), if isfile(f{k}), copyfile(f{k}, OUT); end, end
    return
end
addpath(fullfile(root,'matlab')); addpath(fullfile(root,'matlab','agent'));
W = agent_r4_setup(root);
rmpath(fullfile(root,'matlab','agent')); rmpath(fullfile(root,'matlab'));
r5 = fullfile(root,'matlab','agent','overrides_variants'); ff = dir(fullfile(r5,'*.m'));
for k = 1:numel(ff), copyfile(fullfile(r5, ff(k).name), W); end
A = fullfile(root,'results');
copyfile(fullfile(A,'studies','E3','E3_raw_all.csv'), W); copyfile(fullfile(A,'studies','E4','E4_draws.csv'), W);
copyfile(fullfile(root,'matlab','studies','queue_run.m'), W);
OUT = fullfile(A,'followup_b'); if ~isfolder(OUT), mkdir(OUT); end
cd(W); diary(fullfile(W,'r5.log')); fprintf('R5 START %s W=%s\n', char(datetime('now')), W);
D = r5_defs();

% ---------------- checks: archived values must be reproduced ----------------
chk = {'G40|CL-att|40|4001', 12.4801780388433; 'G40|INDI|50|4001', 13.0562463017982};
J1 = r5_job(D.att, 1, 7, 4001, 0, D); J1.C.go = 40; J1.C.gi = 400;
J2 = r5_job(D.cfgC('INDI', 50), 2, 7, 4001, 0, D);
r1 = agent_r4_runjob(J1); r2 = agent_r4_runjob(J2);
fprintf('CHECK %s %.13f (archived %.13f)\nCHECK %s %.13f (archived %.13f)\n', chk{1,1}, r1.DW, chk{1,2}, chk{2,1}, r2.DW, chk{2,2});
assert(abs(r1.DW - chk{1,2}) < 1e-9 && abs(r2.DW - chk{2,2}) < 1e-9, 'archived values not reproduced');

% ---------------- stage 1: seed-1 grids ----------------
jobs = r5_stage1(D); save('R5S1_jobs.mat', 'jobs'); fprintf('S1 jobs %d\n', numel(jobs));
queue_run(fullfile(W,'R5S1_jobs.mat'), NW); T1 = r5_collect('R5S1_jobs.mat'); writetable(T1, 'R5_stage1.csv');
[sel, cand] = r5_select1(T1, D); writetable(sel, 'R5_seed1_selection.csv'); save('R5_cand.mat', 'cand');

% ---------------- stage 2: guard ----------------
jobs = r5_stage2(cand, D); save('R5S2_jobs.mat', 'jobs'); fprintf('S2 jobs %d\n', numel(jobs));
queue_run(fullfile(W,'R5S2_jobs.mat'), NW); T2 = r5_collect('R5S2_jobs.mat'); writetable(T2, 'R5_stage2.csv');
G = r5_select2(T2, cand, D); writetable(rmfield_tab(G), 'R5_guard_selection.csv'); save('R5_guard.mat', 'G');

% ---------------- stage 3: evaluation ----------------
jobs = r5_stage3(G, D); save('R5S3_jobs.mat', 'jobs'); fprintf('S3 jobs %d\n', numel(jobs));
queue_run(fullfile(W,'R5S3_jobs.mat'), NW); T3 = r5_collect('R5S3_jobs.mat'); writetable(T3, 'R5_stage3.csv');

f = {'R5_stage1.csv','R5_seed1_selection.csv','R5_stage2.csv','R5_guard_selection.csv','R5_stage3.csv','R5_E4_draws.csv','r5.log'};
fprintf('R5 COMPLETE %s\n', char(datetime('now'))); diary off;
for k = 1:numel(f), if isfile(f{k}), copyfile(f{k}, OUT); end, end
end

% =====================================================================================
function D = r5_defs()
g = load('gains.mat','P'); D.P = g.P; e = load('extended_controllers.mat','CC'); CC = e.CC;
s = load('guard_selected_controllers.mat','selected'); z = load('agent_grids.mat','F'); D.F = z.F;
by = @(n) CC(strcmp({CC.name}, n));
D.att = s.selected(1); D.inner = s.selected(3); D.both = s.selected(4); D.lqr = CC(1);
L = by('PRED-both'); L.kco = 0.25; L.kci = 0.25; L.lam = 2; L.lo = 0; L.go = 1280; L.gi = 12800;
L.motmod = 2; L.tau_lp = 0.020; L.name = 'CL-LPF'; D.lpf = L;
D.cfgC = @(name, idx) cfgC(D.F, name, idx);
D.gline = [10 20 40 80 160 320 640 1280 2560 5120];
D.comp = {'CL-att','CL-Inner','CL-Both','CL-LPF'};
D.fc = [0.5 1 2 4 8 16];
f = find(strcmp({D.F.name}, 'INDI')); X = D.F(f).cfg; D.indipp = unique(X(:,1:2), 'rows');
D.nGEO = size(D.F(strcmp({D.F.name},'GEO-DOB')).cfg, 1); D.nINDI = size(X, 1);
D.budget0 = 13.0266788258151;
end

function C = compC(D, fam, go)
switch fam, case 'CL-att', C = D.att; case 'CL-Inner', C = D.inner; case 'CL-Both', C = D.both; case 'CL-LPF', C = D.lpf; end
C.go = go; C.gi = 10*go;
end

function C = indi2C(D, row)   % row = [po pi fc]
C = cfgC(D.F, 'INDI', 1); C.indi_po = row(1); C.indi_pi = row(2); C.indi_ord = 2; C.indi_fc = row(3); C.name = 'INDI-2nd';
end

function J = r5_job(C, tagid, sc, seed, nv, D, S)
if nargin < 7, S = scenario_def(sc); end
J = struct('id', 0, 'tag', '', 'P', D.P, 'C', harm(C), 'S', S, 'seed', seed, 'opt', struct('saveWc', false, 'nv', nv));
J.tag = tagid; %#ok<*NASGU>
end

function jobs = addj(jobs, tag, C, sc, seed, nv, D, S, P)
if nargin < 8 || isempty(S), S = scenario_def(sc); end
J = struct('id', numel(jobs)+1, 'tag', tag, 'P', D.P, 'C', harm(C), 'S', S, 'seed', seed, 'opt', struct('saveWc', false, 'nv', nv));
if nargin >= 9, J.P = P; end
if isempty(jobs), jobs = J; else, jobs(end+1) = J; end
end

function jobs = r5_stage1(D)
jobs = [];
jobs = addj(jobs, 'N1|LQR|0|7|1', D.lqr, 7, 1, 1, D);                                    % budget under N1
for k = 1:numel(D.comp), for go = D.gline, for sc = [2 3 4 7]
    jobs = addj(jobs, sprintf('N1|%s|%d|%d|1', D.comp{k}, go, sc), compC(D, D.comp{k}, go), sc, 1, 1, D);
end, end, end
for nm = {'GEO-DOB','INDI'}
    n = size(D.F(strcmp({D.F.name}, nm{1})).cfg, 1);
    for i = 1:n, for sc = [2 3 4 7]
        jobs = addj(jobs, sprintf('N1|%s|%d|%d|1', nm{1}, i, sc), cfgC(D.F, nm{1}, i), sc, 1, 1, D);
    end, end
end
k = 0;
for r = 1:size(D.indipp,1), for fc = D.fc
    k = k + 1;
    for sc = [2 3 4 7]
        jobs = addj(jobs, sprintf('B4|INDI-2nd|%d|%d|1', k, sc), indi2C(D, [D.indipp(r,:) fc]), sc, 1, 0, D);
    end
end, end
end

function T = r5_collect(jf)
R = agent_r4_qcollect(jf); z = load(jf, 'jobs'); T = R; T.tag = {z.jobs(R.id).tag}';
p = split(string(T.tag), '|'); T.part = p(:,1); T.fam = p(:,2); T.cand = p(:,3); T.sc = double(p(:,4)); T.seed = double(p(:,5));
end

function [sel, cand] = r5_select1(T, D)
ok = @(x) x.Completed & x.RMSE5_mm <= 10000;
b1 = 1.05*T.DW(T.part == "N1" & T.fam == "LQR");
cand = struct(); rows = {};
groups = {'N1', D.comp{:}, 'GEO-DOB', 'INDI'; 'B4', 'INDI-2nd', '', '', '', '', ''};
for g = 1:2
    part = groups{g,1}; budget = b1; if part == "B4", budget = D.budget0; end
    for f = 2:size(groups,2)
        fam = groups{g,f}; if isempty(fam), continue; end
        x = T(T.part == part & T.fam == fam, :); cs = unique(x.cand); Jv = nan(numel(cs),1); DW = Jv; adm = false(numel(cs),1);
        for i = 1:numel(cs)
            y = x(x.cand == cs(i), :); d = y(y.sc == 7, :); jj = y(ismember(y.sc, [2 3 4]), :);
            if height(jj) == 3 && all(ok(jj)), Jv(i) = mean(jj.RMSE5_mm); end
            DW(i) = d.DW; adm(i) = d.Completed && d.DW <= budget && isfinite(Jv(i));
        end
        C = table(cs, Jv, DW, adm, 'VariableNames', {'cand','J','DW7','adm'}); C = sortrows(C, 'J');
        key = matlab.lang.makeValidName([part '_' fam]); cand.(key) = struct('part', part, 'fam', fam, 'tab', C, 'budget', budget);
        a = C(C.adm, :);
        if height(a), rows(end+1,:) = {part, fam, a.cand(1), a.J(1), a.DW7(1), budget, sum(C.adm), height(C)}; %#ok<AGROW>
        else, rows(end+1,:) = {part, fam, "none", NaN, NaN, budget, 0, height(C)}; end %#ok<AGROW>
    end
end
sel = cell2table(rows, 'VariableNames', {'part','fam','cand','J','DW7','budget','n_adm','n_cand'});
end

function jobs = r5_stage2(cand, D)
jobs = []; f = fieldnames(cand);
for i = 1:numel(f)
    c = cand.(f{i}); a = c.tab(c.tab.adm, :); if ~height(a), continue; end
    nv = 1; if c.part == "B4", nv = 0; end
    if any(strcmp(c.fam, D.comp))
        g0 = double(a.cand(1)); gi = find(D.gline == g0); gl = D.gline(max(1, gi-2):gi); list = string(gl);
    else
        list = a.cand(1:min(10, height(a)));
    end
    for j = 1:numel(list)
        Cc = candC(D, c.fam, list(j));
        for sd = 4001:4020, jobs = addj(jobs, sprintf('%s|%s|%s|7|%d', c.part + "G", c.fam, list(j), sd), Cc, 7, sd, nv, D); end
    end
end
end

function C = candC(D, fam, cs)
if any(strcmp(fam, D.comp)), C = compC(D, fam, double(cs)); return; end
if strcmp(fam, 'INDI-2nd')
    k = double(cs); r = ceil(k/numel(D.fc)); q = k - (r-1)*numel(D.fc); C = indi2C(D, [D.indipp(r,:) D.fc(q)]); return
end
C = cfgC(D.F, fam, double(cs));
end

function G = r5_select2(T, cand, D)
G = struct('part', {}, 'fam', {}, 'cand', {}, 'J', {}, 'bound', {}, 'npass', {}, 'ntested', {}, 'C', {});
f = fieldnames(cand);
for i = 1:numel(f)
    c = cand.(f{i}); x = T(T.part == c.part + "G" & T.fam == c.fam, :); if ~height(x), continue; end
    cs = unique(x.cand); bd = nan(numel(cs),1); Jc = bd; pass = false(numel(cs),1);
    for j = 1:numel(cs)
        y = x(x.cand == cs(j), :); bd(j) = max(max(y.DW), mean(y.DW) + 3*std(y.DW));
        pass(j) = all(y.Completed) && height(y) == 20 && bd(j) <= c.budget; Jc(j) = c.tab.J(c.tab.cand == cs(j));
    end
    [~, o] = sort(Jc); k = o(find(pass(o), 1));
    if isempty(k), G(end+1) = struct('part', c.part, 'fam', c.fam, 'cand', "none", 'J', NaN, 'bound', min(bd), 'npass', 0, 'ntested', numel(cs), 'C', []); %#ok<AGROW>
    else, G(end+1) = struct('part', c.part, 'fam', c.fam, 'cand', cs(k), 'J', Jc(k), 'bound', bd(k), 'npass', sum(pass), 'ntested', numel(cs), 'C', candC(D, c.fam, cs(k))); end %#ok<AGROW>
end
end

function jobs = r5_stage3(G, D)
jobs = [];
% N1 / N2 evaluation of N1-guarded profiles and LQR
prof = {}; for i = 1:numel(G), if G(i).part == "N1" && ~isempty(G(i).C), prof(end+1,:) = {G(i).fam, G(i).C}; end, end %#ok<AGROW>
prof(end+1,:) = {'LQR', D.lqr};
for nv = [1 2], for i = 1:size(prof,1), for sc = [1 2 3 4 5 6 7 8 9 10]
    jobs = addj(jobs, sprintf('E%d|%s|G|%d|1', nv, prof{i,1}, sc), prof{i,2}, sc, 1, nv, D);
end, end, end
% INDI-2nd guarded profile, nominal noise model
k = find(arrayfun(@(g) g.part == "B4" && ~isempty(g.C), G));
if ~isempty(k)
    C = G(k).C;
    for sc = 1:10, jobs = addj(jobs, sprintf('B4E|INDI-2nd|G|%d|1', sc), C, sc, 1, 0, D); end
    for sd = 5001:5100, jobs = addj(jobs, sprintf('B4V|INDI-2nd|G|7|%d', sd), C, 7, sd, 0, D); end
    Dr = e4draws();
    for d = 1:numel(Dr)
        Pn = D.P; Pn.tau_m = Dr(d).tm;
        jobs = addj(jobs, sprintf('B4M|INDI-2nd|G|%d|%d', Dr(d).b, Dr(d).seed), C, Dr(d).b, Dr(d).seed, 0, D, Dr(d).S, Pn);
    end
end
end

function Dr = e4draws()
rs = RandStream('mt19937ar', 'Seed', 9000); base = [2 4]; Dr = struct([]);
for b = 1:2
    for n = 1:50
        S = scenario_def(base(b)); S.noise = 1;
        S.sc(1) = 0.9 + 0.3*rand(rs); S.sc(2) = 0.8 + 1.2*rand(rs); S.sc(11) = 0.7 + 0.8*rand(rs);
        S.sc(6) = 0.5 + rand(rs); S.sc(7) = 2 + 3*rand(rs); S.sc(12) = 2*pi*rand(rs); S.sc(9) = 5 + 35*rand(rs);
        S.sc(10) = sign(rand(rs) - 0.5); tm = 0.010 + 0.070*rand(rs);
        Dr(end+1).S = S; Dr(end).tm = tm; Dr(end).seed = 9000 + 50*(b-1) + n; Dr(end).b = base(b); %#ok<AGROW>
    end
end
o = readtable('E4_draws.csv'); fprintf('E4 draws max |dtau_m| %g\n', max(abs(o.tau_m - [Dr.tm]'))); assert(max(abs(o.tau_m - [Dr.tm]')) < 1e-12, 'E4 draws differ');
writetable(table([Dr.seed]', [Dr.b]', [Dr.tm]', 'VariableNames', {'seed','scenario','tau_m'}), 'R5_E4_draws.csv');
end

function T = rmfield_tab(G)
T = struct2table(rmfield(G, 'C'), 'AsArray', true);
end

function C = harm(C)
f = {'indi_po','indi_pi','l1_as','l1_wo','l1_wi','l1_scale','indi_rpm','tau_lp','indi_ord','indi_fc'};
for k = 1:numel(f), if ~isfield(C, f{k}), C.(f{k}) = NaN; end, end
if isnan(C.indi_rpm), C.indi_rpm = 0; end
if isnan(C.indi_ord), C.indi_ord = 1; end
C = orderfields(C);
end

function C = cfgC(F, name, idx)
f = find(strcmp({F.name}, name)); C = agent_apply_cfg(F(f).C, F(f).kind, F(f).cfg(idx,:)); C.name = name;
end
