function out = agent_r4_sim(P, C, S, seed, opt)
%AGENT_R4_SIM  sim_run.m with additional instrumentation (identical dynamics).
%   Option opt.nv = 1 or 2 adds the measurement-path variant
%   N1/N2 (gyro vibration at 1x/2x hover rotor frequency when S.noise = 1, second-order
%   Butterworth gyro low-pass at 40 Hz, position/velocity delay 10 ms (N1) or 20 ms (N2)).
%   opt.nv absent or 0: identical to agent/agent_r4_sim.m.
%   Additional outputs:
%     dlag_o_rms : RMS over t > 5 s of (T_target - T_true)/m0, the thrust lag
%                  component contained in the outer composite target (m/s^2)
%     dlag_i_rms : RMS over t > 5 s of ||J0^-1 (tau_target - tau_true)|| (rad/s^2)
%                  T_true, tau_true from the TRUE rotor speeds (logging only)
%     TV250      : total variation of the rotor commands after down-sampling to
%                  250 Hz, per second ((rad/s)/s)
%     RMSdLPF    : RMS time derivative of the rotor commands passed through the
%                  nominal motor model (tau 20 ms) ((rad/s)/s)
%     Wc_full    : rotor commands at every controller step (only if opt.saveWc)
%   For C.type == 5 with C.indi_rpm == 1, the controller also receives measured
%   rotor speeds y(14:17) = Omega + noise (std opt.rpm_sigma, default 0.01*wmax,
%   only when S.noise == 1; separate random stream seeded with seed + 7777777).
if nargin < 4, seed = 1; end
if nargin < 5, opt = struct(); end
if ~isfield(opt,'saveWc'), opt.saveWc = false; end
if ~isfield(opt,'rpm_sigma'), opt.rpm_sigma = 0.01*P.wmax; end
if ~isfield(opt,'nv'), opt.nv = 0; end
P = comparison_params(P, C);
dt = P.dt; N = round(S.T/dt); dec = round(0.01/dt);
assert(dt > 0 && dec >= 1 && abs(dec*dt-0.01) < 1e-10);
mc = 1; if isfield(P, 'Tc') && ~isempty(P.Tc), mc = max(1, round(P.Tc/dt)); end
Pc = P; Pc.dt = mc*dt;
assert(all([C.tauf, P.tau_m0] >= Pc.dt) && C.lam*Pc.dt <= 1);
x = init_state(P, S); xc = ctrl_init(Pc, C, S); nz = noise_seq(P, S, seed, N);
rpm = isfield(C,'indi_rpm') && C.indi_rpm == 1;
if rpm
    if S.noise == 1, rs = RandStream('mt19937ar','Seed',seed+7777777); nr = opt.rpm_sigma*randn(rs, 4, N);
    else, nr = zeros(4, N); end
end
if opt.nv > 0, MP = r5_meas_init(P, Pc.dt, S, seed, N, dt, opt.nv); end
nl = floor(N/dec) + 1;
L.t = zeros(nl,1); L.p = zeros(nl,3); L.pd = zeros(nl,3); L.q = zeros(nl,4);
L.Wc = zeros(nl,4); L.aux = zeros(nl,22); L.Om = zeros(nl,4);
L.dtrue = zeros(nl,3); L.dphys = zeros(nl,3); L.ref = zeros(nl,10); L.dlo = zeros(nl,1); L.dli = zeros(nl,1);
nW = ceil(N/mc); Wfull = zeros(nW, 4); iw = 0;
tv = 0; Wprev = []; j = 0; dW2 = 0; ninc = 0;
for k = 0:N-1
    t = k*dt;
    [pd, vd, ad, psid] = traj_ref(t, S.traj);
    if mod(k, mc) == 0
        y = measure(x, nz(:,k+1));
        if opt.nv > 0, [y, MP] = r5_meas_step(y, MP, k); end
        if rpm, y = [y; x(14:17) + nr(:,k+1)]; end
        xc_prev = xc;
        [Wc, xc, aux] = ctrl_step(xc, y, [pd; vd; ad; psid], Pc, C);
        if ~isempty(Wprev), d = Wc - Wprev; tv = tv + sum(abs(d)); dW2 = dW2 + sum(d.^2); ninc = ninc + 1; end
        Wprev = Wc; iw = iw + 1; Wfull(iw,:) = Wc';
    end
    if mod(k, dec) == 0
        j = j + 1;
        L.t(j) = t; L.p(j,:) = x(1:3)'; L.pd(j,:) = pd'; L.q(j,:) = x(7:10)';
        L.Wc(j,:) = Wc'; L.aux(j,:) = aux'; L.Om(j,:) = x(14:17)';
        f0 = plant_deriv(x, Wc, t, P, S.sc);
        L.dtrue(j,:) = (f0(4:6) - aux(1:3))';
        Rt = quat2R(x(7:10)/norm(x(7:10)));
        ueff_true = Rt(:,3)*P.k*sum(x(14:17).^2)/P.m0 - [0;0;P.g];
        L.dphys(j,:) = (f0(4:6) - ueff_true)';
        L.ref(j,:) = [pd; vd; ad; psid]';
        [L.dlo(j), L.dli(j)] = lag_terms(P, C, xc_prev, aux, x);
    end
    x = rk4(@(xx) plant_deriv(xx, Wc, t, P, S.sc), x, dt);
    x(7:10) = x(7:10)/norm(x(7:10));
    if any(~isfinite(x)) || norm(x(1:3) - pd) > 50, break; end
end
f = fieldnames(L); for i = 1:numel(f), L.(f{i}) = L.(f{i})(1:j,:); end
out = L; out.dWrms = sqrt(dW2/max(ninc,1)/4);
out.failed = any(~isfinite(x)) || norm(x(1:3) - pd) > 50;
out.wmin = P.wmin; out.wmax = P.wmax; out.elapsed = (k+1)*dt; out.TV = tv/out.elapsed;
out.completed = ~out.failed && k == N-1; out.xc_final = xc;
i5 = L.t > 5;
out.dlag_o_rms = sqrt(mean(L.dlo(i5).^2)); out.dlag_i_rms = sqrt(mean(L.dli(i5).^2));
Wf = Wfull(1:iw,:); Tc = Pc.dt;
d4 = round(0.004/Tc); if d4 < 1, d4 = 1; end
W250 = Wf(1:d4:end,:); out.TV250 = sum(abs(diff(W250)),'all')/max(out.elapsed,eps);
a = Tc/0.02; yv = zeros(size(Wf)); yv(1,:) = Wf(1,:);
for n = 2:size(Wf,1), yv(n,:) = yv(n-1,:) + a*(Wf(n-1,:) - yv(n-1,:)); end
dy = diff(yv)/Tc; out.RMSdLPF = sqrt(mean(dy(:).^2));
if opt.saveWc, out.Wc_full = Wf; out.Tc = Tc; end
end

function [dlo, dli] = lag_terms(P, C, xcp, aux, x)
% Lag component in the target at the start of the step (state before update).
ix = P.ix; Ttrue = P.k*sum(x(14:17).^2); taut = P.M(2:4,:)*(x(14:17).^2);
T = aux(13); w = x(11:13); alpha = aux(7:9); tau = P.J0*alpha + cross(w, P.J0*w);
Ttg = T; tautg = tau;
if C.type == 2 && isfield(C,'motmod')
    Omh = xcp(ix.Omh(1):ix.Omh(2));
    po = ~isfield(C,'predict_outer') || C.predict_outer; pin = ~isfield(C,'predict_inner') || C.predict_inner;
    if C.motmod == 1 && po, Ttg = P.k*sum(Omh.^2); end
    if C.motmod == 1 && pin, tautg = P.M(2:4,:)*(Omh.^2); end
    if C.motmod == 2, Ttg = Omh(1); tautg = Omh(2:4); end
end
dlo = (Ttg - Ttrue)/P.m0; dli = norm(P.J0\(tautg - taut));
end

function x = rk4(f, x, h)
k1 = f(x); k2 = f(x + h/2*k1); k3 = f(x + h/2*k2); k4 = f(x + h*k3);
x = x + h/6*(k1 + 2*k2 + 2*k3 + k4);
end

function MP = r5_meas_init(P, Tc, S, seed, N, dt, nv)
% Measurement-path variant. Constants fixed before the runs.
Oh = sqrt(P.m0*P.g/(4*P.k)); f1 = Oh/(2*pi); f2 = 2*f1;
a1 = 2*P.sig_w*sqrt(2); a2 = P.sig_w*sqrt(2);
MP.vib = zeros(3, N);
if S.noise == 1
    rs = RandStream('mt19937ar', 'Seed', seed + 5555555); ph = 2*pi*rand(rs, 3, 2);
    t = (0:N-1)*dt;
    MP.vib = a1*sin(2*pi*f1*t + ph(:,1)) + a2*sin(2*pi*f2*t + ph(:,2));
end
fc = 40; K = tan(pi*fc*Tc); q = sqrt(2); nrm = 1 + q*K + K^2;      % bilinear 2nd-order Butterworth
MP.b = [K^2, 2*K^2, K^2]/nrm; MP.a = [1, 2*(K^2-1)/nrm, (1 - q*K + K^2)/nrm];
dl = [0.010 0.020]; MP.zg = []; MP.nd = round(dl(nv)/Tc); MP.buf = []; MP.ib = 0;
end

function [y, MP] = r5_meas_step(y, MP, k)
g = y(11:13) + MP.vib(:, k+1);
if isempty(MP.zg)                                                  % filter initialized at steady state for the first sample
    MP.zg = [(1 - MP.b(1))*g, (MP.b(3) - MP.a(3))*g];               % steady state for a constant input
end
yo = MP.b(1)*g + MP.zg(:,1);                                       % transposed direct form II
MP.zg(:,1) = MP.b(2)*g - MP.a(2)*yo + MP.zg(:,2);
MP.zg(:,2) = MP.b(3)*g - MP.a(3)*yo;
y(11:13) = yo;
if isempty(MP.buf), MP.buf = repmat(y(1:6), 1, MP.nd + 1); end    % delay line filled with the first sample
MP.ib = mod(MP.ib, MP.nd + 1) + 1; MP.buf(:, MP.ib) = y(1:6);
io = mod(MP.ib, MP.nd + 1) + 1; y(1:6) = MP.buf(:, io);
end
