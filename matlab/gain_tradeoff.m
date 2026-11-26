%GAIN_TRADEOFF  Tracking accuracy vs uncertainty-model accuracy over the
%   adaptation gain for the CL-Both law (other tuned parameters fixed).
%   For every gamma_o of the tuning grid (gamma_i = 10 gamma_o): RMSE5 and
%   d_phys-estimation error (DHATP) in S4, hover activity DW in S7.
%   Same for CL-att, for comparison. Saves gain_tradeoff.mat / .csv.
clear; clc;
load('gains.mat', 'P', 'C');
G = [5 10 20 40 80 160 320 640 1280 2560 5120]; names = {C.name};   % grid of tune_grid.m
cl = [find(strcmp(names, 'CL-att')) find(strcmp(names, 'PROPOSED'))];
if isempty(gcp('nocreate')), parpool('Processes'); end
jobs = cartesian_jobs(1:numel(G), 1:numel(cl))'; nj = size(jobs,1);
r = nan(nj,1); dh = nan(nj,1); dw = nan(nj,1); f = false(nj,1);
S4 = scenario_def(4); S7 = scenario_def(7);
parfor n = 1:nj
    Cn = C(cl(jobs(n,2))); Cn.go = G(jobs(n,1)); Cn.gi = 10*G(jobs(n,1));
    o = sim_run(P, Cn, S4, 1); M = metrics(o, S4);
    r(n) = M.RMSE5; dh(n) = M.DHATP; f(n) = M.failed;
    o = sim_run(P, Cn, S7, 1); M7 = metrics(o, S7); dw(n) = M7.DW;
end
RG = reshape(r, numel(G), numel(cl)); HG = reshape(dh, numel(G), numel(cl));
WG = reshape(dw, numel(G), numel(cl)); FG = reshape(f, numel(G), numel(cl));
T = table(G(:), 1e3*RG(:,1), HG(:,1), WG(:,1), 1e3*RG(:,2), HG(:,2), WG(:,2), ...
    'VariableNames', {'gamma_o','CLatt_RMSE5_mm','CLatt_DHATP','CLatt_DW7','PROP_RMSE5_mm','PROP_DHATP','PROP_DW7'});
disp(T); writetable(T, 'gain_tradeoff.csv');
save('gain_tradeoff.mat', 'G', 'RG', 'HG', 'WG', 'FG', 'cl', 'names');
