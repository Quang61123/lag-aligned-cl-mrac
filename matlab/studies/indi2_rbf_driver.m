function indi2_rbf_driver(root, NW, part, Wres)
%INDI2_RBF_DRIVER  Two follow-up studies with the selection rules of r5_driver.
%   A) INDI-2nd cut-off beyond the archived grid: f_c in {32, 64, 128} Hz for the 16 (kappa_p, kappa_a)
%      pairs, merged with the archived 96 candidates (f_c 0.5-16 Hz); seed-1 rule, 20-seed guard on the
%      ten lowest-cost admissible candidates, validation (seeds 5001-5100), S1-S10 and fresh draws E4.
%   B) Composite laws without RBF neurons (bias, linear and gyroscopic-product terms only):
%      Lin-CL-att (commanded thrust/torque in the targets), Lin-CL-Both (motor model) and
%      Lin-CL-LPF (first-order filter, tau_LP = 20 ms); other hyperparameters as the guarded RBF
%      profiles; gain line {10 ... 5120}; seed-1 rule; guard over the selected gain and the two
%      gains below; same evaluation as A.
%   root: repository root; NW: number of workers (0: run the jobs in this MATLAB session);
%   part: 'A', 'B' or 'AB' (default); Wres: existing workspace to resume after stage 1.
%   Outputs: results/indi2_rbf/*.csv.
if nargin < 3, part = 'AB'; end
old = pwd; c0 = onCleanup(@() cd(old));
if nargin < 4
addpath(fullfile(root,'matlab')); addpath(fullfile(root,'matlab','agent'));
W = agent_r4_setup(root);
rmpath(fullfile(root,'matlab','agent')); rmpath(fullfile(root,'matlab'));
ov = fullfile(root,'matlab','agent','overrides_variants'); ff = dir(fullfile(ov,'*.m'));
for k = 1:numel(ff), if ~startsWith(ff(k).name, 'r5_'), copyfile(fullfile(ov, ff(k).name), W); end, end
A = fullfile(root,'results'); OUT = fullfile(A,'indi2_rbf'); if ~isfolder(OUT), mkdir(OUT); end
copyfile(fullfile(A,'studies','E4','E4_draws.csv'), W);
copyfile(fullfile(A,'followup_b','R5_stage1.csv'), W); copyfile(fullfile(A,'followup_b','R5_stage2.csv'), W);
copyfile(fullfile(root,'matlab','studies','queue_run.m'), W);
else
W = Wres; A = fullfile(root,'results'); OUT = fullfile(A,'indi2_rbf');
end
cd(W); diary(fullfile(W,'indi2_rbf.log')); fprintf('START %s W=%s NW=%d\n', char(datetime('now')), W, NW);
D = defs();
if nargin < 4

% reproduction check: archived INDI-2nd seed-1 S7 activity of the selected candidate (index 60)
T0 = readtable('R5_stage1.csv','TextType','string'); T0.cand = string(T0.cand); a = T0(T0.part=="B4" & T0.cand=="60" & T0.sc==7, :);
r = agent_r4_runjob(job(1, 'chk', indi2C(D, [D.indipp(10,:) 16]), 7, 1, 0, D));
fprintf('CHECK INDI-2nd 60 S7 DW %.13f archived %.13f\n', r.DW, a.DW); assert(abs(r.DW - a.DW) < 1e-9, 'archived value not reproduced');

% ---------------- stage 1: seed-1 grids ----------------
jobs = [];
if contains(part,'A')
    for i = 1:size(D.indipp,1), for fc = D.fcnew, for sc = [2 3 4 7]
        jobs = add(jobs, sprintf('A1|INDI-2nd|%g_%g_%g|%d|1', D.indipp(i,1), D.indipp(i,2), fc, sc), indi2C(D, [D.indipp(i,:) fc]), sc, 1, D);
    end, end, end
end
if contains(part,'B')
    for k = 1:numel(D.lin), for go = D.gline, for sc = [2 3 4 7]
        jobs = add(jobs, sprintf('B1|%s|%d|%d|1', D.lin{k}, go, sc), linC(D, D.lin{k}, go), sc, 1, D);
    end, end, end
end
T1 = runq(jobs, 'S1', NW); writetable(T1, 'IR_stage1.csv');
else
T1 = readtable('IR_stage1.csv', 'TextType', 'string'); T1.cand = string(T1.cand); fprintf('RESUME from IR_stage1.csv (%d rows)\n', height(T1));
end
[sel, cand] = select1(T1, D, part); writetable(sel, 'IR_seed1_selection.csv'); disp(sel);

% ---------------- stage 2: guard ----------------
jobs = []; G2 = readtable('R5_stage2.csv','TextType','string'); G2.cand = string(G2.cand); reuse = table();
for i = 1:numel(cand)
    c = cand(i); a = c.tab(c.tab.adm, :); if ~height(a), continue; end
    if c.fam == "INDI-2nd", list = a.key(1:min(10, height(a)));
    else, g0 = double(a.key(1)); gi = find(D.gline == g0); list = string(D.gline(max(1, gi-2):gi)); end
    for j = 1:numel(list)
        if c.fam == "INDI-2nd" && endsWith(list(j), "old")       % archived guard runs of the original grid
            y = G2(G2.part=="B4G" & G2.fam=="INDI-2nd" & G2.cand==extractBefore(list(j),"_old"), :);
            if height(y) == 20, y.key = repmat(list(j), 20, 1); y.Completed = double(y.Completed); reuse = [reuse; y(:, {'key','DW','Completed','seed'})]; continue; end %#ok<AGROW>
        end
        for sd = 4001:4020, jobs = add(jobs, sprintf('%s2|%s|%s|7|%d', c.tag, c.fam, list(j), sd), candC(D, c.fam, list(j)), 7, sd, D); end
    end
end
T2 = runq(jobs, 'S2', NW); writetable(T2, 'IR_stage2.csv'); writetable(reuse, 'IR_stage2_archived.csv');
G = select2(T2, reuse, cand, D); writetable(struct2table(rmfield(G,'C'), 'AsArray', true), 'IR_guard_selection.csv'); disp(struct2table(rmfield(G,'C'), 'AsArray', true));

% ---------------- stage 3: evaluation of guarded profiles ----------------
jobs = []; Dr = e4draws();
for i = 1:numel(G)
    if isempty(G(i).C), continue; end
    if G(i).fam == "INDI-2nd" && G(i).cand == "60_old", fprintf('INDI-2nd selection unchanged (archived evaluation applies)\n'); continue; end
    C = G(i).C; f = G(i).fam;
    for sc = 1:10, jobs = add(jobs, sprintf('E3|%s|G|%d|1', f, sc), C, sc, 1, D); end
    for sd = 5001:5100, jobs = add(jobs, sprintf('V3|%s|G|7|%d', f, sd), C, 7, sd, D); end
    for d = 1:numel(Dr), Pn = D.P; Pn.tau_m = Dr(d).tm; jobs = add(jobs, sprintf('M3|%s|G|%d|%d', f, Dr(d).b, Dr(d).seed), C, Dr(d).b, Dr(d).seed, D, Dr(d).S, Pn); end
end
T3 = runq(jobs, 'S3', NW); writetable(T3, 'IR_stage3.csv');
f = {'IR_stage1.csv','IR_seed1_selection.csv','IR_stage2.csv','IR_stage2_archived.csv','IR_guard_selection.csv','IR_stage3.csv','indi2_rbf.log'};
fprintf('COMPLETE %s\n', char(datetime('now'))); diary off;
for k = 1:numel(f), if isfile(f{k}), copyfile(f{k}, OUT); end, end
end

% =====================================================================================
function D = defs()
g = load('gains.mat','P'); D.P = g.P; e = load('extended_controllers.mat','CC'); CC = e.CC;
s = load('guard_selected_controllers.mat','selected'); z = load('agent_grids.mat','F'); D.F = z.F;
by = @(n) CC(strcmp({CC.name}, n));
D.att = s.selected(1); D.both = s.selected(4);
L = by('PRED-both'); L.kco = 0.25; L.kci = 0.25; L.lam = 2; L.lo = 0; L.go = 1280; L.gi = 12800;
L.motmod = 2; L.tau_lp = 0.020; L.name = 'CL-LPF'; D.lpf = L;
D.lin = {'Lin-CL-att','Lin-CL-Both','Lin-CL-LPF'};
D.gline = [10 20 40 80 160 320 640 1280 2560 5120];
D.fcold = [0.5 1 2 4 8 16]; D.fcnew = [32 64 128];
X = D.F(strcmp({D.F.name}, 'INDI')).cfg; D.indipp = unique(X(:,1:2), 'rows');
D.budget0 = 13.0266788258151;
D.mo = [ones(7,1); zeros(8,1)]; D.mi = [ones(10,1); zeros(8,1)];    % RBF neurons removed
assert(numel(D.mo) == D.P.no && numel(D.mi) == D.P.ni, 'regressor size');
end

function C = linC(D, fam, go)
switch fam, case 'Lin-CL-att', C = D.att; case 'Lin-CL-Both', C = D.both; case 'Lin-CL-LPF', C = D.lpf; end
C.mask_o = D.mo; C.mask_i = D.mi; C.go = go; C.gi = 10*go; C.name = fam;
end

function C = indi2C(D, row)
C = cfgC(D.F, 'INDI', 1); C.indi_po = row(1); C.indi_pi = row(2); C.indi_ord = 2; C.indi_fc = row(3); C.name = 'INDI-2nd';
end

function C = candC(D, fam, key)
if fam ~= "INDI-2nd", C = linC(D, char(fam), double(key)); return; end
if endsWith(key, "_old")
    k = double(extractBefore(key, "_old")); r = ceil(k/numel(D.fcold)); q = k - (r-1)*numel(D.fcold);
    C = indi2C(D, [D.indipp(r,:) D.fcold(q)]);
else
    v = double(split(key, "_")); C = indi2C(D, v');
end
end

function J = job(id, tag, C, sc, seed, nv, D, S, P)
if nargin < 8 || isempty(S), S = scenario_def(sc); end
if nargin < 9, P = D.P; end
J = struct('id', id, 'tag', tag, 'P', P, 'C', harm(C), 'S', S, 'seed', seed, 'opt', struct('saveWc', false, 'nv', nv));
end

function jobs = add(jobs, tag, C, sc, seed, D, S, P)
if nargin < 7, S = []; end
if nargin < 8, P = D.P; end
J = job(numel(jobs)+1, tag, C, sc, seed, 0, D, S, P);
if isempty(jobs), jobs = J; else, jobs(end+1) = J; end
end

function T = runq(jobs, name, NW)
if isempty(jobs), T = table(); return; end
jf = fullfile(pwd, ['IR_' name '_jobs.mat']); save(jf, 'jobs'); fprintf('%s jobs %d %s\n', name, numel(jobs), char(datetime('now')));
if NW > 0
    queue_run(jf, NW);
else                                                   % in-process: clear claims without a result, then work the queue
    [d, b] = fileparts(jf); Q = fullfile(d, [b '_q']);
    if isfolder(Q), cl = dir(fullfile(Q, 'claim_*')); for i = 1:numel(cl), if ~isfile(fullfile(Q, ['res_' cl(i).name(7:end) '.mat'])), rmdir(fullfile(Q, cl(i).name)); end, end, end
    agent_r4_qworker(jf, 0);
end
R = agent_r4_qcollect(jf); T = R; T.tag = string({jobs(R.id).tag}');
p = split(T.tag, '|'); T.part = p(:,1); T.fam = p(:,2); T.cand = p(:,3); T.sc = double(p(:,4)); T.seed = double(p(:,5));
end

function [sel, cand] = select1(T, D, part)
ok = @(x) x.Completed & x.RMSE5_mm <= 10000;
cand = struct('tag', {}, 'fam', {}, 'tab', {}); rows = {};
fams = {}; if contains(part,'A'), fams{end+1} = 'INDI-2nd'; end
if contains(part,'B'), fams = [fams D.lin]; end
O = readtable('R5_stage1.csv','TextType','string'); O.cand = string(O.cand); O = O(O.part=="B4", :);
for f = 1:numel(fams)
    fam = string(fams{f});
    if fam == "INDI-2nd"
        x = T(T.fam == fam, :); xo = O; xo.cand = xo.cand + "_old"; x = [x(:, {'cand','sc','RMSE5_mm','DW','Completed'}); xo(:, {'cand','sc','RMSE5_mm','DW','Completed'})]; tg = "A";
    else
        x = T(T.fam == fam, :); tg = "B";
    end
    cs = unique(x.cand); Jv = nan(numel(cs),1); DW = Jv; adm = false(numel(cs),1); fc = Jv;
    for i = 1:numel(cs)
        y = x(x.cand == cs(i), :); d = y(y.sc == 7, :); jj = y(ismember(y.sc, [2 3 4]), :);
        if height(jj) == 3 && all(ok(jj)), Jv(i) = mean(jj.RMSE5_mm); end
        DW(i) = d.DW; adm(i) = d.Completed && d.DW <= D.budget0 && isfinite(Jv(i));
        if fam == "INDI-2nd", Cc = candC(D, fam, cs(i)); fc(i) = Cc.indi_fc; end
    end
    C = table(cs, Jv, DW, adm, fc, 'VariableNames', {'key','J','DW7','adm','fc'}); C = sortrows(C, 'J');
    cand(end+1) = struct('tag', tg, 'fam', fam, 'tab', C); %#ok<AGROW>
    writetable(C, sprintf('IR_grid_%s.csv', matlab.lang.makeValidName(fam)));
    a = C(C.adm, :);
    if height(a), rows(end+1,:) = {fam, a.key(1), a.J(1), a.DW7(1), a.fc(1), sum(C.adm), height(C)}; %#ok<AGROW>
    else, rows(end+1,:) = {fam, "none", NaN, NaN, NaN, 0, height(C)}; end %#ok<AGROW>
end
sel = cell2table(rows, 'VariableNames', {'fam','cand','J','DW7','fc','n_adm','n_cand'});
end

function G = select2(T, reuse, cand, D)
G = struct('fam', {}, 'cand', {}, 'J', {}, 'bound', {}, 'npass', {}, 'ntested', {}, 'C', {});
for i = 1:numel(cand)
    c = cand(i); x = table();
    if height(T), x = T(T.fam == c.fam, {'cand','DW','Completed','seed'}); x.Properties.VariableNames{1} = 'key'; x.Completed = double(x.Completed); end
    if c.fam == "INDI-2nd" && height(reuse), x = [x; reuse]; end %#ok<AGROW>
    if ~height(x), continue; end
    cs = unique(x.key); bd = nan(numel(cs),1); Jc = bd; pass = false(numel(cs),1);
    for j = 1:numel(cs)
        y = x(x.key == cs(j), :); bd(j) = max(max(y.DW), mean(y.DW) + 3*std(y.DW));
        pass(j) = all(y.Completed) && height(y) == 20 && bd(j) <= D.budget0; Jc(j) = c.tab.J(c.tab.key == cs(j));
    end
    [~, o] = sort(Jc); k = o(find(pass(o), 1));
    if isempty(k), G(end+1) = struct('fam', c.fam, 'cand', "none", 'J', NaN, 'bound', min(bd), 'npass', 0, 'ntested', numel(cs), 'C', []); %#ok<AGROW>
    else, G(end+1) = struct('fam', c.fam, 'cand', cs(k), 'J', Jc(k), 'bound', bd(k), 'npass', sum(pass), 'ntested', numel(cs), 'C', candC(D, c.fam, cs(k))); end %#ok<AGROW>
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
o = readtable('E4_draws.csv'); assert(max(abs(o.tau_m - [Dr.tm]')) < 1e-12, 'E4 draws differ');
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
