function [J, act] = tune_eval(P, C, cfg, So, design_sc, budget)
%TUNE_EVAL  Cost of one tuning candidate (used by controller_design.m).
%   cfg = [gamma_o, l_o, kc, lambda] or [NaN NaN NaN NaN mu] for B1.
if numel(cfg) == 5
    C.mu_o = cfg(5); C.mu_i = cfg(5);
else
    C.go = cfg(1); C.gi = 10*cfg(1); C.lo = cfg(2); C.li = 5*cfg(2);
    C.kco = cfg(3); C.kci = cfg(3); C.lam = cfg(4);
end
J = inf;
on = sim_run(P, C, So, 1); act = on.dWrms;
if on.failed || on.dWrms > budget, return; end
J = 0;
for s = design_sc
    o = sim_run(P, C, scenario_def(s), 1);
    if o.failed, J = inf; return; end
    e = o.p - o.pd; i5 = o.t > 5;
    J = J + sqrt(mean(sum(e(i5,:).^2, 2)))/numel(design_sc);
end
end
