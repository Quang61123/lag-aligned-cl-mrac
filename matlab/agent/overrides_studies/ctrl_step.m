function [Wc, xc, aux] = ctrl_step(xc, y, ref, P, C)
%CTRL_STEP  One sampling period of the cascade controller (all variants).
%   y   = measured [p(3); v(3); q(4); w(3)]
%   ref = [p_d(3); v_d(3); a_d(3); psi_d]
%   C   = controller configuration (see controller_design.m)
%     C.type = 1 : nominal LQR cascade (no adaptation)
%     C.type = 2 : MRAC family (linear / NN regressor, optional CRM and
%                  composite learning) - conventional MRAC, ablations, CL-Both
%     C.type = 4 : GEO-DOB benchmark (geo_dob_step.m)
%     C.type = 5 : INDI benchmark (indi_step.m)
%     C.type = 6 : L1 adaptive augmentation benchmark (l1_step.m)
%     C.motmod = 2 (CL-LPF, study E1b): composite targets from the COMMANDED [T; tau]
%                passed through a linear first-order filter C.tau_lp (no motor model)
%     C.type = 3 : reconstructed baseline B1 (offline-trained FFNN position +
%                  RNN attitude imitation of MRAC, threshold-triggered online BP)
%   Wc  = commanded rotor speeds (rad/s)
%   aux = [u_lim(3); u_ad(3); alpha(3); alpha_ad(3); T; e_o(3); e_i(3); e_R(3)]
if C.type == 4
    [Wc,xc,aux]=geo_dob_step(xc,y,ref,P,C); return
end
if C.type == 5                     % INDI benchmark (indi_step.m)
    [Wc,xc,aux]=indi_step(xc,y,ref,P,C); return
end
if C.type == 6                     % L1 adaptive augmentation benchmark (l1_step.m)
    [Wc,xc,aux]=l1_step(xc,y,ref,P,C); return
end
dt = P.dt; ix = P.ix;
p = y(1:3); v = y(4:6); q = y(7:10)/norm(y(7:10)); w = y(11:13);
pd = ref(1:3); vd = ref(4:6); ad = ref(7:9); psid = ref(10);
k1o = P.Ko(1); k2o = P.Ko(2); k1i = P.Ki(1); k2i = P.Ki(2);

%% ================= OUTER (translational) LOOP =================
zm = xc(ix.zm(1):ix.zm(2)); pm = zm(1:3); vm = zm(4:6);
ubl = ad - k1o*(p - pd) - k2o*(v - vd);           % nominal (LQR) law
eo  = [p - pm; v - vm];
so  = P.Po(1,2)*eo(1:3) + P.Po(2,2)*eo(4:6);      % e' P B  (per axis)
Pho = C.mask_o.*phi_outer(v, ubl, P);
uad = zeros(3,1);
rres_o = zeros(3,1);
if C.type == 2
    Wo = reshape(xc(ix.Wo(1):ix.Wo(2)), P.no, 3);
    uad = -Wo'*Pho;
    if C.kr > 0                                    % residual (UDE-type) estimator:
        yo0 = (v - xc(ix.vf(1):ix.vf(2)))/C.tauf - xc(ix.uof(1):ix.uof(2));
        rres_o = yo0 - Wo'*xc(ix.Phof(1):ix.Phof(2));   % filtered prediction error
        rres_o = max(min(rres_o, C.rlim), -C.rlim);
        uad = uad - C.kr*rres_o;                   % compensates what the NN misses
    end
elseif C.type == 3
    [ub1, xc] = b1_outer(xc, p, v, pd, vd, ad, so, P, C);
    uad = ub1 - ubl;                               % B1 replaces the law
end
u = ubl + uad;

% thrust vector, tilt limit, desired attitude
F = P.m0*(u + [0;0;P.g]);
F(3) = max(F(3), 0.2*P.m0*P.g);
Fxy = norm(F(1:2)); Fmax = tan(P.tilt_max)*F(3);
if Fxy > Fmax, F(1:2) = F(1:2)*Fmax/Fxy; end
ulim = F/P.m0 - [0;0;P.g];
R  = quat2R(q);
T  = F'*R(:,3);
b3 = F/norm(F);
b1c = [cos(psid); sin(psid); 0];
b2 = cross(b3, b1c); b2 = b2/norm(b2);
b1 = cross(b2, b3);
qd = R2quat([b1 b2 b3]);

%% ================= INNER (attitude) LOOP =================
qm = xc(ix.qm(1):ix.qm(2)); qm = qm/norm(qm);
wm = xc(ix.wm(1):ix.wm(2));
eR  = qerr(qd, q);                 % attitude error of q w.r.t. command
eRm = qerr(qd, qm);                % reference-model attitude error
abl = -k1i*eR - k2i*w;             % nominal (LQR) law, w_d = 0
etil = qerr(qm, q);                % q relative to reference model
ei  = [etil; w - wm];
si  = P.Pi(1,2)*ei(1:3) + P.Pi(2,2)*ei(4:6);
Phi = C.mask_i.*phi_inner(w, abl, P);
aad = zeros(3,1);
if C.type == 2
    Wi = reshape(xc(ix.Wi(1):ix.Wi(2)), P.ni, 3);
    aad = -Wi'*Phi;
    if C.kri > 0
        yi0 = (w - xc(ix.wf(1):ix.wf(2)))/C.tauf - xc(ix.uif(1):ix.uif(2));
        rres_i = yi0 - Wi'*xc(ix.Phif(1):ix.Phif(2));
        rres_i = max(min(rres_i, 10*C.rlim), -10*C.rlim);
        aad = aad - C.kri*rres_i;
    end
elseif C.type == 3
    [ab1, xc] = b1_inner(xc, eR, w, si, P, C);
    aad = ab1 - abl;
end
alpha = abl + aad;
tau = P.J0*alpha + cross(w, P.J0*w);

% control allocation and rotor-speed command
O2 = P.Minv*[T; tau];
Wc = sqrt(min(max(O2, 0), P.wmax^2));

%% ================= ADAPTATION / MODEL UPDATES =================
if C.type == 2
    % --- outer: Lyapunov (MRAC) term + composite-learning term
    Wo = reshape(xc(ix.Wo(1):ix.Wo(2)), P.no, 3);
    vf  = xc(ix.vf(1):ix.vf(2)); uof = xc(ix.uof(1):ix.uof(2));
    Phof = xc(ix.Phof(1):ix.Phof(2));
    if C.kco > 0
        % composite learning: implicit stable damping for frozen PSD Q;
        % this is not unconditional closed-loop stability:
        % (I + dt go kc Qo) W+ = W + dt go (Pho so' + kc Ro)
        Qo = reshape(xc(ix.Qo(1):ix.Qo(2)), P.no, P.no);
        Ro = reshape(xc(ix.Ro(1):ix.Ro(2)), P.no, 3);
        Wo = (eye(P.no) + dt*C.go*C.kco*Qo) \ (Wo + dt*C.go*(Pho*so' + C.kco*Ro));
        yo = (v - vf)/C.tauf - uof;                % filtered (dv/dt - u_eff)
        Qo = Qo + dt*C.lam*(Phof*Phof' - Qo);
        Ro = Ro + dt*C.lam*(Phof*yo' - Ro);
        xc(ix.Qo(1):ix.Qo(2)) = Qo(:); xc(ix.Ro(1):ix.Ro(2)) = Ro(:);
    else
        Wo = Wo + dt*C.go*(Pho*so');                % MRAC (gradient) law
    end
    Wo = proj_fro(Wo, C.Wmax_o);
    xc(ix.Wo(1):ix.Wo(2)) = Wo(:);
    xc(ix.vf(1):ix.vf(2))   = vf  + dt/C.tauf*(v - vf);
    Omh = xc(ix.Omh(1):ix.Omh(2));                 % rotor speeds predicted by the
    if C.motmod == 1 && (~isfield(C,'predict_outer') || C.predict_outer) % outer predictor
        Th = P.k*sum(Omh.^2);
    elseif C.motmod == 2                         % CL-LPF: commanded thrust through a linear LPF
        Th = Omh(1);
    else
        Th = T;
    end
    if C.ueff == 1
        ueff = R(:,3)*Th/P.m0 - [0;0;P.g];        % acceleration realised by the measured attitude
    else
        ueff = ulim;                              % commanded acceleration (ablation)
    end
    xc(ix.uof(1):ix.uof(2)) = uof + dt/C.tauf*(ueff - uof);
    xc(ix.Phof(1):ix.Phof(2)) = Phof + dt/C.tauf*(Pho - Phof);
    % --- inner
    Wi = reshape(xc(ix.Wi(1):ix.Wi(2)), P.ni, 3);
    wf = xc(ix.wf(1):ix.wf(2)); uif = xc(ix.uif(1):ix.uif(2));
    Phif = xc(ix.Phif(1):ix.Phif(2));
    if C.kci > 0
        Qi = reshape(xc(ix.Qi(1):ix.Qi(2)), P.ni, P.ni);
        Ri = reshape(xc(ix.Ri(1):ix.Ri(2)), P.ni, 3);
        Wi = (eye(P.ni) + dt*C.gi*C.kci*Qi) \ (Wi + dt*C.gi*(Phi*si' + C.kci*Ri));
        yi = (w - wf)/C.tauf - uif;                % filtered (dw/dt - alpha)
        Qi = Qi + dt*C.lam*(Phif*Phif' - Qi);
        Ri = Ri + dt*C.lam*(Phif*yi' - Ri);
        xc(ix.Qi(1):ix.Qi(2)) = Qi(:); xc(ix.Ri(1):ix.Ri(2)) = Ri(:);
    else
        Wi = Wi + dt*C.gi*(Phi*si');
    end
    Wi = proj_fro(Wi, C.Wmax_i);
    xc(ix.Wi(1):ix.Wi(2)) = Wi(:);
    xc(ix.wf(1):ix.wf(2))   = wf  + dt/C.tauf*(w - wf);
    if C.motmod == 1 && (~isfield(C,'predict_inner') || C.predict_inner) % inner predictor
        tauh = P.M(2:4,:)*(Omh.^2);                % the predicted rotor speeds
        aeff = P.J0 \ (tauh - cross(w, P.J0*w));
    elseif C.motmod == 2                         % CL-LPF: commanded torque through a linear LPF
        aeff = P.J0 \ (Omh(2:4) - cross(w, P.J0*w));
    else
        aeff = alpha;
    end
    xc(ix.uif(1):ix.uif(2)) = uif + dt/C.tauf*(aeff - uif);
    xc(ix.Phif(1):ix.Phif(2)) = Phif + dt/C.tauf*(Phi - Phif);
end

% --- reference models (closed-loop reference model when l > 0)
pm_n = pm + dt*(vm + C.lo*(p - pm));
vm_n = vm + dt*(ad - k1o*(pm - pd) - k2o*(vm - vd) + C.lo*(v - vm));
xc(ix.zm(1):ix.zm(2)) = [pm_n; vm_n];
wm_n = wm + dt*(-k1i*eRm - k2i*wm + C.li*(w - wm));
qm_n = qm + dt*0.5*quatmul(qm, [0; wm + C.li*etil]);
xc(ix.qm(1):ix.qm(2)) = qm_n/norm(qm_n);
xc(ix.wm(1):ix.wm(2)) = wm_n;

Omh = xc(ix.Omh(1):ix.Omh(2));
if isfield(C,'motmod') && C.motmod == 2                     % CL-LPF: slot holds [T_f; tau_f],
    xc(ix.Omh(1):ix.Omh(2)) = Omh + dt/C.tau_lp*([T; tau] - Omh);   % linear first-order filter of [T; tau]
else
    xc(ix.Omh(1):ix.Omh(2)) = Omh + dt/P.tau_m0*(Wc - Omh);   % nominal motor model
end
aux = [ulim; uad; alpha; aad; T; eo(1:3); etil; eR];
end

%% ------------------------------------------------------------------
function e = qerr(qa, qb)
% 2*vector(qa^{-1}*qb), with shortest quaternion representative.
% Relative axes belong to qa; body-rate subtraction is a local approximation.
qe = quatmul([qa(1); -qa(2:4)], qb);
if qe(1) < 0, qe = -qe; end
e = 2*qe(2:4);
end

function W = proj_fro(W, Wmax)
% discrete projection onto the Frobenius ball ||W||_F <= Wmax
nW = norm(W, 'fro');
if nW > Wmax, W = W*(Wmax/nW); end
end

function [u, xc] = b1_outer(xc, p, v, pd, vd, ad, so, P, C)
% Baseline B1 position controller: 3-layer FFNN (10 tanh neurons) shared
% by the three axes, trained offline on MRAC data, online BP when |e|>thr.
ix = P.ix;
th = xc(ix.B1o(1):ix.B1o(2));
W1 = reshape(th(1:40), 10, 4); W2 = th(41:51)';
u = zeros(3,1); dW1 = zeros(10,4); dW2 = zeros(1,11);
ep = pd - p;
for i = 1:3
    xin = [ep(i)/P.nn_sc(1); (vd(i)-v(i))/P.nn_sc(2); ad(i)/P.nn_sc(3); 1];
    h = tanh(W1*xin);
    u(i) = P.as*(W2*[h; 1]);
    if abs(ep(i)) > C.B1thr
        g2 = [h; 1]';
        g1 = ((W2(1:10)'.*(1 - h.^2))*xin');
        dW2 = dW2 - C.mu_o*so(i)*g2;
        dW1 = dW1 - C.mu_o*so(i)*g1;
    end
end
W1 = W1 + P.dt*dW1; W2 = W2 + P.dt*dW2;
xc(ix.B1o(1):ix.B1o(2)) = [W1(:); W2(:)];
end

function [a, xc] = b1_inner(xc, eR, w, si, P, C)
% Baseline B1 attitude controller: Elman RNN (10 tanh neurons, context =
% previous hidden state) shared by the three axes, executed at 100 Hz.
ix = P.ix;
th = xc(ix.B1i(1):ix.B1i(2));
W1 = reshape(th(1:130), 10, 13); W2 = th(131:141)';
H  = reshape(xc(ix.B1h(1):ix.B1h(2)), 10, 3);
a  = xc(ix.B1u(1):ix.B1u(2));
cnt = xc(ix.cnt(1));
if cnt <= 0                                % 100 Hz update
    dW1 = zeros(10,13); dW2 = zeros(1,11);
    for i = 1:3
        xin = [-eR(i)/P.nn_sc(4); -w(i)/P.nn_sc(5); H(:,i); 1];
        h = tanh(W1*xin);
        a(i) = P.als*(W2*[h; 1]);
        if abs(eR(i)) > C.B1thr
            dW2 = dW2 - C.mu_i*si(i)*[h; 1]';
            dW1 = dW1 - C.mu_i*si(i)*((W2(1:10)'.*(1 - h.^2))*xin');
        end
        H(:,i) = h;
    end
    W1 = W1 + 0.01*dW1; W2 = W2 + 0.01*dW2;
    xc(ix.B1i(1):ix.B1i(2)) = [W1(:); W2(:)];
    xc(ix.B1h(1):ix.B1h(2)) = H(:);
    xc(ix.B1u(1):ix.B1u(2)) = a;
    cnt = round(0.01/P.dt);
end
xc(ix.cnt(1)) = cnt - 1;
end
