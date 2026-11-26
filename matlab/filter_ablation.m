%FILTER_ABLATION  Ablation A4: is the motor model "lag-aware" or a low-pass filter?
%   The realised thrust/torques of the CL-Both law come from a first-order
%   motor model with time constant tau_m0 (= 20 ms). A4 replaces tau_m0 by
%   tau_LP in {5, 10, 15, 20, 25, 30, 40, 60, 80} ms (controller side only), i.e. the commanded
%   rotor speeds are low-pass filtered with tau_LP before the thrust/torques are
%   formed; tau_LP = 0 is CL-att (commanded thrust/torques). This is done for
%   the nominal plant (tau_m = 20 ms) and for a slow plant (tau_m = 60 ms).
%   If lag matching matters, the best tau_LP should follow the plant; if only
%   the filtering matters, it should not.
%   For every case the adaptation gain is swept over the tuning grid with
%   kc = 0.25, lambda = 2, l = 0 (the tuned values of CL-att and PROPOSED);
%   cost J = mean RMSE5 over S2-S4, activity = hover DW in S7 (with noise);
%   budget = 1.05 x LQR activity on the same plant.
%   Saves filter_ablation.mat / .csv.
clear; clc;
load('gains.mat', 'P', 'C');
names = {C.name}; ip = find(strcmp(names, 'PROPOSED')); il = find(strcmp(names, 'LQR'));
G = [5 10 20 40 80 160 320 640 1280 2560 5120];
tlp = [0 0.005 0.010 0.015 0.020 0.025 0.030 0.040 0.060 0.080]; tpl = [0.020 0.060];
% Finer grid around the motor time constants; points already in filter_ablation.mat are reused
old = []; if exist('filter_ablation.mat', 'file'), old = load('filter_ablation.mat', 'R', 'DW', 'FL', 'tlp', 'tpl', 'G'); end
if isempty(gcp('nocreate')), parpool('Processes'); end
% LQR reference activity per plant
blq = zeros(size(tpl));
for p = 1:numel(tpl)
    Pn = P; Pn.tau_m = tpl(p); o = sim_run(Pn, C(il), scenario_def(7), 1); blq(p) = o.dWrms;
end
jobs = cartesian_jobs(1:numel(G), 1:numel(tlp), 1:numel(tpl), 1:4)'; nj = size(jobs,1);
r = nan(nj,1); dw = nan(nj,1); fl = false(nj,1);
scs = [2 3 4 7];
todo = true(nj,1);
if ~isempty(old) && isequal(old.G, G)
    for n = 1:nj
        j = jobs(n,:); a0 = find(abs(old.tlp - tlp(j(2))) < 1e-9); p0 = find(abs(old.tpl - tpl(j(3))) < 1e-9);
        if ~isempty(a0) && ~isempty(p0)
            r(n) = old.R(j(1),a0,p0,j(4)); dw(n) = old.DW(j(1),a0,p0,j(4)); fl(n) = old.FL(j(1),a0,p0,j(4)); todo(n) = false;
        end
    end
end
idx = find(todo); rn = nan(numel(idx),1); dwn = rn; fln = false(numel(idx),1);
parfor q = 1:numel(idx)
    n = idx(q);
    j = jobs(n,:); Pn = P; Pn.tau_m = tpl(j(3)); Cn = C(ip);
    Cn.go = G(j(1)); Cn.gi = 10*G(j(1));
    if tlp(j(2)) == 0, Cn.motmod = 0; else, Pn.tau_m0 = tlp(j(2)); end
    S = scenario_def(scs(j(4))); o = sim_run(Pn, Cn, S, 1); M = metrics(o, S);
    rn(q) = M.RMSE5; dwn(q) = M.DW; fln(q) = M.failed;
end
r(idx) = rn; dw(idx) = dwn; fl(idx) = fln;
sz = [numel(G) numel(tlp) numel(tpl) 4];
R = reshape(r, sz); DW = reshape(dw, sz); FL = reshape(fl, sz);
J = mean(R(:,:,:,1:3), 4); J(any(FL(:,:,:,1:3), 4)) = inf; ACT = DW(:,:,:,4);
% best admissible cost per (tau_LP, plant) at budget factors 1.05, 1.25, 1.4
bfs = [1.05 1.25 1.40]; Jbest = inf(numel(tlp), numel(tpl), numel(bfs)); gbest = nan(size(Jbest));
for a = 1:numel(tlp), for p = 1:numel(tpl), for b = 1:numel(bfs)
    ok = ACT(:,a,p) <= bfs(b)*blq(p) & isfinite(J(:,a,p));
    Jt = J(:,a,p); Jt(~ok) = inf;
    if any(ok), [Jbest(a,p,b), g] = min(Jt); gbest(a,p,b) = G(g); end
end, end, end
rows = {};
for p = 1:numel(tpl), for a = 1:numel(tlp)
    rows(end+1,:) = {1e3*tpl(p), 1e3*tlp(a), 1e3*Jbest(a,p,1), gbest(a,p,1), 1e3*Jbest(a,p,2), 1e3*Jbest(a,p,3), ...
        1e3*J(G == 2560, a, p), ACT(G == 2560, a, p)}; %#ok<SAGROW>
end, end
T = cell2table(rows, 'VariableNames', {'tau_m_ms','tau_LP_ms','J105_mm','go105','J125_mm','J140_mm','J_go2560_mm','DW7_go2560'});
disp(T); fprintf('LQR hover activity: %s rad/s\n', mat2str(blq, 4));
writetable(T, 'filter_ablation.csv');
save('filter_ablation.mat', 'R', 'DW', 'FL', 'J', 'ACT', 'G', 'tlp', 'tpl', 'blq', 'Jbest', 'gbest', 'bfs');
