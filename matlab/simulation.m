%SIMULATION  Runs all controllers on S1-S10 (S2-S4 design, others validation).
%   Saves results.mat (100 Hz logs) and metrics_S<k>.csv.
clear; clc;
load('gains.mat', 'P', 'C');
scen = 1:10; nC = numel(C);
R = cell(numel(scen), nC); Mt = cell(numel(scen), nC);
if isempty(gcp('nocreate')), parpool('Processes'); end
jobs = cartesian_jobs(scen, 1:nC)'; nj = size(jobs,1); out = cell(nj,1);
parfor n = 1:nj
    S = scenario_def(jobs(n,1));
    out{n} = sim_run(P, C(jobs(n,2)), S, 1);
end
for n = 1:nj
    R{jobs(n,1), jobs(n,2)} = rmfield(out{n}, 'xc_final');
    Mt{jobs(n,1), jobs(n,2)} = metrics(out{n}, scenario_def(jobs(n,1)));
end
names = {C.name};
for s = scen
    S = scenario_def(s);
    T = struct2table([Mt{s,:}]);
    T = addvars(T, names', 'Before', 1, 'NewVariableNames', 'Controller');
    writetable(T, sprintf('metrics_S%d.csv', s));
    fprintf('\n=== %s ===\n', S.name); disp(T);
end
save('results.mat', 'R', 'Mt', 'names', 'scen', '-v7.3');
fprintf('Saved results.mat and metrics_S*.csv\n');
