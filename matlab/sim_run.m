function out = sim_run(P, C, S, seed)
%SIM_RUN  Closed-loop simulation (RK4, fixed step P.dt, ZOH control).
%   Same plant, sensors, noise sequence, references and disturbances for
%   every controller; only C differs.
%   Optional P.Tc: controller sampling period (multiple of P.dt, default P.dt).
%   The controller then runs every Tc with dt = Tc in all its discrete
%   updates; the plant is still integrated with RK4 at P.dt (ZOH input).
if nargin < 4, seed = 1; end
dt = P.dt; N = round(S.T/dt); dec = round(0.01/dt);
assert(dt > 0 && dec >= 1 && abs(dec*dt-0.01) < 1e-10, ...
    'Plant step must divide the 10 ms logging interval.');
if isfield(P,'Tc') && ~isempty(P.Tc)
    assert(P.Tc >= dt && abs(P.Tc/dt-round(P.Tc/dt)) < 1e-10, ...
        'Controller period must be an integer multiple of plant step.');
end
assert(all([C.tauf, P.tau_m0] >= max(dt, get_period(P))) && ...
    C.lam*max(dt,get_period(P)) <= 1, ...
    'Euler filter/model updates and PSD covariance require nonnegative convex weights.');
mc = 1; if isfield(P, 'Tc') && ~isempty(P.Tc), mc = max(1, round(P.Tc/dt)); end
Pc = P; Pc.dt = mc*dt;
x = init_state(P, S);
xc = ctrl_init(Pc, C, S);
nz = noise_seq(P, S, seed, N);
nl = floor(N/dec) + 1;
L.t = zeros(nl,1); L.p = zeros(nl,3); L.pd = zeros(nl,3); L.q = zeros(nl,4);
L.Wc = zeros(nl,4); L.aux = zeros(nl,22); L.Om = zeros(nl,4);
L.dtrue = zeros(nl,3); L.dphys = zeros(nl,3); L.y = zeros(nl,13); L.ref = zeros(nl,10); L.v = zeros(nl,3); L.w = zeros(nl,3);
tv = 0; Wprev = []; j = 0; dW2 = 0; ninc = 0;
for k = 0:N-1
    t = k*dt;
    [pd, vd, ad, psid] = traj_ref(t, S.traj);
    if mod(k, mc) == 0
        y = measure(x, nz(:,k+1));
        [Wc, xc, aux] = ctrl_step(xc, y, [pd; vd; ad; psid], Pc, C);
        if ~isempty(Wprev), d = Wc - Wprev; tv = tv + sum(abs(d)); dW2 = dW2 + sum(d.^2); ninc = ninc + 1; end
        Wprev = Wc;
    end
    if mod(k, dec) == 0
        j = j + 1;
        L.t(j) = t; L.p(j,:) = x(1:3)'; L.pd(j,:) = pd'; L.q(j,:) = x(7:10)';
        L.Wc(j,:) = Wc'; L.aux(j,:) = aux'; L.Om(j,:) = x(14:17)';
        f0 = plant_deriv(x, Wc, t, P, S.sc);          % true lumped uncertainty
        L.dtrue(j,:) = (f0(4:6) - aux(1:3))';         % d = dv/dt - u_cmd
        Rt = quat2R(x(7:10)/norm(x(7:10)));           % physical part: dv/dt minus the
        ueff_true = Rt(:,3)*P.k*sum(x(14:17).^2)/P.m0 - [0;0;P.g];   % acceleration
        L.dphys(j,:) = (f0(4:6) - ueff_true)';        % realised by the TRUE thrust
        L.y(j,:) = y'; L.ref(j,:) = [pd; vd; ad; psid]'; L.v(j,:) = x(4:6)'; L.w(j,:) = x(11:13)';
    end
    x = rk4(@(xx) plant_deriv(xx, Wc, t, P, S.sc), x, dt, t, Wc, P, S);
    x(7:10) = x(7:10)/norm(x(7:10));
    if any(~isfinite(x)) || norm(x(1:3) - pd) > 50, break; end
end
f = fieldnames(L);
for i = 1:numel(f), L.(f{i}) = L.(f{i})(1:j,:); end
out = L; out.TV = tv/S.T; out.dWrms = sqrt(dW2/max(ninc,1)/4);   % per control sample
out.failed = any(~isfinite(x)) || norm(x(1:3) - pd) > 50;
out.xc_final = xc;
out.wmin = P.wmin; out.wmax = P.wmax;
out.elapsed = (k+1)*dt; out.TV = tv/out.elapsed;
out.completed = ~out.failed && k == N-1;
end

function Tc = get_period(P)
Tc = P.dt;
if isfield(P,'Tc') && ~isempty(P.Tc), Tc = P.Tc; end
end

function x = rk4(f, x, h, varargin)
k1 = f(x); k2 = f(x + h/2*k1); k3 = f(x + h/2*k2); k4 = f(x + h*k3);
x = x + h/6*(k1 + 2*k2 + 2*k3 + k4);
end
