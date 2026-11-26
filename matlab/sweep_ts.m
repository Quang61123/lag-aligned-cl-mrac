%SWEEP_TS  Sensitivity to the controller sampling period (tuned gains unchanged).
%   Controller period Ts in {1, 2, 4} ms (single rate, ZOH); the plant is still
%   integrated at 1 kHz. Deterministic S2 and S4, plus the randomised S4
%   Monte Carlo (same 50 draws as montecarlo_v2) for the adaptive controllers.
%   Saves sweep_ts.mat and sweep_ts.csv.
clear; clc;
load('gains.mat', 'P', 'C');
Tss = [0.001 0.002 0.004]; scs = [2 4]; cs = 1:numel(C); names = {C.name};
if isempty(gcp('nocreate')), parpool('Processes'); end
% ---- deterministic S2, S4 -------------------------------------------------
jobs = cartesian_jobs(1:numel(Tss), 1:numel(scs), cs)'; nj = size(jobs,1);
r = nan(nj,1); f = false(nj,1); dw = nan(nj,1); tv = nan(nj,1);
parfor n = 1:nj
    Pn = P; Pn.Tc = Tss(jobs(n,1)); S = scenario_def(scs(jobs(n,2)));
    o = sim_run(Pn, C(jobs(n,3)), S, 1); M = metrics(o, S);
    r(n) = M.RMSE5; f(n) = M.failed; dw(n) = M.DW; tv(n) = M.TV;
end
sz = [numel(Tss) numel(scs) numel(cs)];
RS = reshape(r, sz); FS = reshape(f, sz); DS = reshape(dw, sz); VS = reshape(tv, sz);
% ---- randomised S4 Monte Carlo (draws of montecarlo_v2) ---------------------
MCv = load('montecarlo_v2.mat', 'D'); D = MCv.D([MCv.D.b] == 2);
cmc = find(~ismember(names, {'LQR', 'B1'}));
Tmc = Tss(2:end);
jobs = cartesian_jobs(1:numel(D), 1:numel(Tmc), 1:numel(cmc))'; nj = size(jobs,1);
rm = nan(nj,1); fm = false(nj,1);
parfor n = 1:nj
    d = D(jobs(n,1)); Pn = P; Pn.tau_m = d.tm; Pn.Tc = Tmc(jobs(n,2));
    o = sim_run(Pn, C(cmc(jobs(n,3))), d.S, d.seed); M = metrics(o, d.S);
    rm(n) = M.RMSE5; fm(n) = M.failed;
end
RMC = reshape(rm, numel(D), numel(Tmc), numel(cmc)); FMC = reshape(fm, numel(D), numel(Tmc), numel(cmc));
% ---- table ----------------------------------------------------------------
rows = {};
for i = 1:numel(Tss), for s = 1:numel(scs), for c = cs
    rows(end+1,:) = {1e3*Tss(i), sprintf('S%d', scs(s)), names{c}, 1e3*RS(i,s,c), DS(i,s,c), VS(i,s,c), FS(i,s,c)}; %#ok<SAGROW>
end, end, end
T = cell2table(rows, 'VariableNames', {'Ts_ms','Scenario','Controller','RMSE5_mm','DW','TV','failed'});
disp(T); writetable(T, 'sweep_ts.csv');
save('sweep_ts.mat', 'RS', 'FS', 'DS', 'VS', 'Tss', 'scs', 'names', 'RMC', 'FMC', 'Tmc', 'cmc');
