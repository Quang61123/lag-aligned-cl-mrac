function P = design_specs()
%DESIGN_SPECS  All plant parameters, specifications and ASSUMPTIONS.
%   Every value not given in the baseline reference (Madebo et al., IEEE Access
%   12:36183-36201, 2024) is marked  % ASSUMED  and listed in README.md.
%
%   Baseline values used here (from the baseline reference):
%     m = 0.468 kg (baseline reference, Table I); l = 0.225 m; max control efforts U1 = 13.07 N, U4 = 0.25 Nm
%     (consistent with k = 2.98e-6, b = 1.14e-7 and a 10000 rpm motor);
%     position reference model 4/(s^2+2.76s+4) (ts = 3 s, OS = 5 %);
%     attitude reference model 4/(s^2+4s+4) (ts = 2 s, OS = 0);
%     FFNN (position) and RNN (attitude): 3 layers, 10 hidden neurons,
%     5000 / 4000 training samples, online BP when |e| > 5e-4;
%     robustness tests: J = 2 J0, cd = (1+0.1 t) cd0, ca = (1+0.01 t) ca0,
%     disturbances sin(3t) and sin(0.03t); helix xd = cos t, yd = sin t, zd = t,
%     psi_d = -0.5 rad; photography path at 9 m altitude, 2 m/s.

%% ---------------- Plant (simulation model) ----------------
P.g   = 9.81;
P.m   = 0.468;                       % kg   baseline reference, Table I
P.l   = 0.225;                       % m    (baseline)
P.k   = 2.98e-6;                     % N s^2   thrust factor (Luukkonen 2011; matches U1max)
P.b   = 1.14e-7;                     % N m s^2 drag factor   (Luukkonen 2011; matches U4max)
P.J   = diag([4.856e-3 4.856e-3 8.801e-3]);   % kg m^2 (Luukkonen 2011; also in the baseline reference)
P.IM  = 3.357e-5;                    % kg m^2 rotor inertia (Luukkonen 2011)  % ASSUMED
P.cd  = 0.25*[1;1;1];                % kg/s translational drag (Luukkonen 2011) % ASSUMED
P.ca  = 1.0e-3*[1;1;1];              % N m s rotational drag                   % ASSUMED
P.wmax = 10000*2*pi/60;              % rad/s motor speed limit (10000 rpm, baseline)
P.wmin = 0;
P.tau_m = 0.02;                      % s first-order motor lag (unmodelled in design) % ASSUMED

%% ---------------- Nominal design model (controller knowledge) --------------
P.m0  = P.m;   P.J0 = P.J;           % nominal values used by every controller

%% ---------------- Sampling ----------------
P.dt  = 1e-3;                        % s  plant RK4 step = controller period % ASSUMED

%% ---------------- Common specification (identical for all controllers) -----
% Outer loop: LQR on double integrator, Q = diag(16, 0.01), R = 1
%   -> wn = 2 rad/s, zeta = 0.71: ts ~ 3 s, OS ~ 4 %  (meets the baseline spec)
P.Qo = diag([16 0.01]);  P.Ro = 1;
% Inner loop: LQR, Q = diag(1e4, 0.01), R = 1 -> wn = 10 rad/s, zeta = 0.71
P.Qi = diag([1e4 0.01]); P.Ri = 1;                                    % ASSUMED
P.tilt_max = 35*pi/180;              % rad maximum commanded tilt         % ASSUMED
P.Lyap_Qo = eye(2); P.Lyap_Qi = eye(2);   % Q in A_m'P + P A_m = -Q        % ASSUMED

%% ---------------- Sensors (scenario S5 / Monte Carlo) ----------------
P.sig_p = 0.01;    % m      position noise std          % ASSUMED
P.sig_v = 0.02;    % m/s    velocity noise std          % ASSUMED
P.sig_a = 0.005;   % rad    attitude noise std (per axis rotation vector) % ASSUMED
P.sig_w = 0.01;    % rad/s  gyro noise std              % ASSUMED

%% ---------------- Disturbances (S4/S5) ----------------
% Force (N, world frame) and torque (N m, body frame) disturbances
P.dF_amp  = [0.30; 0.30; 0.20];      % ASSUMED amplitudes
P.dtau_amp = [0.01; 0.01; 0.005];    % ASSUMED amplitudes

%% ---------------- Neural-network regressors (all composite configurations) --
P.vs = 3;  P.as = 5;                 % normalisation (m/s, m/s^2)
P.ws = 3;  P.als = 20;               % normalisation (rad/s, rad/s^2)
[c1,c2,c3] = ndgrid([-1 1],[-1 1],[-1 1]);
P.rbf_c = [c1(:) c2(:) c3(:)]';      % 3 x 8 centres (normalised)
P.rbf_w = 1.0;                       % width
P.no = 1+3+3+8;                      % outer regressor size
P.ni = 1+3+3+3+8;                    % inner regressor size
P.nol = 1+3+3;                       % linear (conventional MRAC) outer regressor
P.nil = 1+3+3;                       % linear inner regressor

%% ---------------- Simulation ----------------
P.T_helix = 30;  P.T_photo = 60;
end
