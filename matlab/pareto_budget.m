%PARETO_BUDGET  Dependence of the comparison on the actuator-noise budget.
%   The equal-budget tuning (controller_design.m) evaluates the cost J (mean
%   RMSE5 over S2-S4) only for candidates inside the budget 1.05 x LQR. Here J
%   is also evaluated for every grid candidate of MRAC, NN-MRAC, CL-ucmd,
%   CL-att and PROPOSED whose hover activity (S7) lies between 1.05 and
%   1.5 x LQR, so that the best admissible cost can be computed for any
%   budget factor b in [1, 1.5]. Saves pareto_budget.mat / .csv.
clear; clc;
load('gains.mat', 'P', 'C');
lqr = P.budget/1.05; So = scenario_def(7); dsc = [2 3 4];
fn = {'MRAC', 'NN_MRAC', 'CL_ucmd', 'CL_att', 'PROPOSED'};
nm = {'MRAC', 'NN-MRAC', 'CL-ucmd', 'CL-att', 'PROPOSED'};
jobs = zeros(0, 2);
for k = 1:numel(fn)
    t = P.tune.(fn{k});
    idx = find(~isfinite(t.J) & isfinite(t.act) & t.act > P.budget & t.act <= 1.5*lqr);
    jobs = [jobs; k*ones(numel(idx),1) idx(:)]; %#ok<AGROW>
end
if isempty(gcp('nocreate')), parpool('Processes'); end
Jn = inf(size(jobs,1), 1);
parfor n = 1:size(jobs,1)
    k = jobs(n,1); t = P.tune.(fn{k}); c = find(strcmp({C.name}, nm{k}));
    Jn(n) = tune_eval(P, C(c), t.cfg(jobs(n,2),:), So, dsc, inf);
end
Jall = struct();
for k = 1:numel(fn)
    t = P.tune.(fn{k}); J = t.J; J(t.act > P.budget) = inf;   % keep admissible values
    sel = jobs(:,1) == k; J(jobs(sel,2)) = Jn(sel);
    Jall.(fn{k}) = struct('cfg', t.cfg, 'J', J, 'act', t.act);
end
bf = [1.00 1.05 1.10 1.15 1.20 1.25 1.30 1.35 1.40 1.45 1.50];
Jb = inf(numel(bf), numel(fn)); gb = nan(numel(bf), numel(fn));
for k = 1:numel(fn)
    A = Jall.(fn{k});
    for i = 1:numel(bf)
        ok = A.act <= bf(i)*lqr & isfinite(A.J);
        Jt = A.J; Jt(~ok) = inf;
        if any(ok), [Jb(i,k), j] = min(Jt); gb(i,k) = A.cfg(j,1); end
    end
end
T = array2table([bf(:) 1e3*Jb gb], 'VariableNames', [{'budget_factor'}, strcat('J_', fn), strcat('go_', fn)]);
disp(T); writetable(T, 'pareto_budget.csv');
save('pareto_budget.mat', 'Jall', 'bf', 'Jb', 'gb', 'fn', 'nm', 'lqr');
