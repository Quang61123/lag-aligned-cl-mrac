function M = metrics(o, S)
%METRICS  Performance metrics of one simulation run (100 Hz logs).
%   RMSE      3-D position RMSE over the whole run (m)
%   RMSE5     3-D position RMSE for t > 5 s (steady tracking) (m)
%   MAXE5     maximum 3-D position error for t > 5 s (m)
%   IAE       integral of the 3-D error norm (m s)
%   PSIE      RMS yaw error (deg)
%   TV        mean total variation of the rotor-speed commands ((rad/s)/s)
%   DW        RMS sample-to-sample rotor-command change (rad/s)
%   WSAT      fraction of samples with a rotor command at its limit (%)
%   DHAT      RMS error of the outer uncertainty estimate w.r.t. d_o = dv/dt - u
%   DHATP     RMS error w.r.t. the physical part d_phys = dv/dt - u_eff(true thrust)
%   For the set-point scenario (traj 3) also rise/settling time, overshoot,
%   steady-state error of x and z (2 % band).
e  = o.p - o.pd; en = vecnorm(e, 2, 2); t = o.t; dt = t(2) - t(1);
i5 = t > 5;
M.RMSE  = sqrt(mean(en.^2));
M.RMSE5 = sqrt(mean(en(i5).^2));
M.MAXE5 = max(en(i5));
M.IAE   = sum(en)*dt;
psi = atan2(2*(o.q(:,1).*o.q(:,4) + o.q(:,2).*o.q(:,3)), 1 - 2*(o.q(:,3).^2 + o.q(:,4).^2));
M.PSIE  = sqrt(mean(rad2deg(mod(psi - o.ref(:,10) + pi, 2*pi) - pi).^2));
M.TV    = o.TV;
M.DW    = o.dWrms;
M.WSAT  = 100*mean(any(o.Wc >= 0.999*get_limit(o) | o.Wc <= 1e-6, 2));
dhat = -o.aux(:,4:6);
M.DHAT  = sqrt(mean(sum((dhat(i5,:) - o.dtrue(i5,:)).^2, 2)));
M.DHATP = sqrt(mean(sum((dhat(i5,:) - o.dphys(i5,:)).^2, 2)));   % vs d_phys (composite target)
M.failed = o.failed;
if S.traj == 3
    for ax = [1 3]
        p0 = o.p(1,ax); pf = o.pd(end,ax); y = (o.p(:,ax) - p0)/(pf - p0);
        tr1 = t(find(y >= 0.1, 1)); tr2 = t(find(y >= 0.9, 1));
        if isempty(tr1) || isempty(tr2), tr = NaN; else, tr = tr2 - tr1; end
        out = find(abs(y - 1) > 0.02, 1, 'last');
        if isempty(out), ts = 0; elseif out == numel(t), ts = NaN; else, ts = t(out+1); end
        nm = 'xz'; nm = nm((ax==3)+1);
        M.(['Tr_' nm]) = tr; M.(['Ts_' nm]) = ts;
        M.(['OS_' nm]) = 100*max(0, max(y) - 1);
        M.(['SSE_' nm]) = abs(mean(o.p(t > S.T - 1, ax)) - pf);
    end
end
end

function wmax = get_limit(o)
% Archived logs predate parameter metadata; fallback is the design value.
if isfield(o,'wmax'), wmax = o.wmax; else, p0 = design_specs(); wmax = p0.wmax; end
end
