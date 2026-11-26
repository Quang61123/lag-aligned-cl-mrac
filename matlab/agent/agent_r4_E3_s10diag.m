function agent_r4_E3_s10diag(which)
%AGENT_R4_E3_S10DIAG  E3.3: S10 (fast helix) diagnosis of the guarded INDI profile and guarded CL-Both.
%   which = 'INDI' or 'CLBoth'. Writes E3_s10diag_<which>.csv: rotor saturation fraction, tilt statistics,
%   share of samples at the tilt limit, error growth (first versus last 10 s), completion.
g = load('gains.mat','P'); P = g.P; z = load('E3b_jobs.mat'); t = {z.jobs.tag};
switch which
case 'INDI', J = z.jobs(strcmp(t, 'bench|INDI|71|10')); C = J.C;
case 'CLBoth', s = load('guard_selected_controllers.mat','selected'); C = s.selected(4); J = z.jobs(strcmp(t, 'bench|INDI|71|10')); J.C = C;
end
o = agent_r4_sim(J.P, J.C, J.S, J.seed, J.opt);
q = o.q; if size(q,1) ~= 4, q = q.'; end
tilt = acosd(max(-1, min(1, 1 - 2*(q(2,:).^2 + q(3,:).^2))));
if isfield(C, 'tilt_max'), tmax = rad2deg(C.tilt_max); elseif isfield(P, 'tilt_max'), tmax = rad2deg(P.tilt_max); else, tmax = NaN; end
Wc = o.Wc; if size(Wc,1) ~= 4, Wc = Wc.'; end
sat = mean(any(Wc >= o.wmax - 1e-9 | Wc <= o.wmin + 1e-9, 1));
p = o.p; pd = o.pd; if size(p,1) ~= 3, p = p.'; pd = pd.'; end
e = vecnorm(p - pd); tt = o.t(:).'; T = tt(end);
e1 = sqrt(mean(e(tt >= 5 & tt < 15).^2)); e2 = sqrt(mean(e(tt >= T - 10).^2));
R = table(string(which), 100*sat, max(tilt), prctile_(tilt, 95), tmax, 100*mean(tilt >= tmax - 0.5), 1000*e1, 1000*e2, 1000*max(e(tt >= 5)), o.completed, o.failed, ...
    'VariableNames', {'Profile','RotorSatPct','TiltMaxDeg','TiltP95Deg','TiltLimitDeg','AtTiltLimitPct','RMSE_5to15s_mm','RMSE_last10s_mm','MaxErr_mm','Completed','Failed'});
writetable(R, sprintf('E3_s10diag_%s.csv', which)); disp(R);
end
function v = prctile_(x, p)
x = sort(x(:)); n = numel(x); pos = min(max(p/100*n + 0.5, 1), n); lo = floor(pos); hi = min(lo+1, n); v = x(lo) + (pos-lo)*(x(hi)-x(lo));
end
