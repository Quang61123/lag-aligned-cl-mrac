function r = agent_r4_runjob(J)
%AGENT_R4_RUNJOB  One simulation job -> metrics row (struct).
o = agent_r4_sim(J.P, J.C, J.S, J.seed, J.opt); m = metrics(o, J.S);
r = struct('id', J.id, 'RMSE5_mm', 1000*m.RMSE5, 'MAXE5_mm', 1000*m.MAXE5, 'DW', m.DW, 'TV', m.TV, ...
    'DHATP', m.DHATP, 'WSAT', m.WSAT, 'Completed', o.completed, 'Failed', o.failed, ...
    'dlag_o', o.dlag_o_rms, 'dlag_i', o.dlag_i_rms, 'TV250', o.TV250, 'RMSdLPF', o.RMSdLPF, 'Wc_full', []);
if isfield(J.opt,'saveWc') && J.opt.saveWc, r.Wc_full = o.Wc_full; end
end
