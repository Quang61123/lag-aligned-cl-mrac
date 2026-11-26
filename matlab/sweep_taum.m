%SWEEP_TAUM  Sensitivity to the (unmodelled / mismatched) motor time constant.
%   Plant tau_m in {10, 20, 40, 60, 80} ms, controllers keep the nominal 20 ms.
%   Scenario S4 (photography path + disturbances). Saves sweep_taum.mat/.csv.
clear; clc;
load('gains.mat', 'P', 'C');
tms = [0.010 0.020 0.040 0.060 0.080]; cs = 1:numel(C);
S = scenario_def(4);
if isempty(gcp('nocreate')), parpool('Processes'); end
jobs = cartesian_jobs(1:numel(tms), cs)'; nj = size(jobs,1); r = nan(nj,1); f = false(nj,1); dw = nan(nj,1);
parfor n = 1:nj
    Pn = P; Pn.tau_m = tms(jobs(n,1));
    o = sim_run(Pn, C(jobs(n,2)), S, 1); M = metrics(o, S);
    r(n) = M.RMSE5; f(n) = M.failed; dw(n) = M.DW;
end
RT = reshape(r, numel(tms), numel(cs)); FT = reshape(f, numel(tms), numel(cs)); DT = reshape(dw, numel(tms), numel(cs));
names = {C.name};
T = array2table(1e3*RT, 'VariableNames', matlab.lang.makeValidName(names));
T = addvars(T, 1e3*tms', 'Before', 1, 'NewVariableNames', 'tau_m_ms');
disp(T); writetable(T, 'sweep_taum.csv');
save('sweep_taum.mat', 'RT', 'FT', 'DT', 'tms', 'names');
