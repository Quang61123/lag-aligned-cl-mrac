%CONTROL_DESIGN  Plant, nominal closed loop and stability analysis.
%   * reference models (common specification) and Lyapunov matrices
%   * linearised cascade (per horizontal axis) incl. inner loop and motor lag:
%     closed-loop poles, gain/phase/delay margins, robustness range in the
%     inertia scale and motor time constant
%   * linear prediction vs. nonlinear simulation of the set-point step (S6)
%   * CRM / composite-learning stability conditions
%   Saves design_analysis.mat
clear; clc;
[P, ~] = setup_params();
A = [0 1; 0 0]; B = [0; 1];
Amo = A - B*P.Ko; Ami = A - B*P.Ki;
[wno, zo] = damp(Amo); [wni, zi] = damp(Ami);
fprintf('Outer RM: wn = %.3f rad/s, zeta = %.3f\n', wno(1), zo(1));
fprintf('Inner RM: wn = %.3f rad/s, zeta = %.3f\n', wni(1), zi(1));
so = stepinfo(ss(Amo, B*P.Ko(1), [1 0], 0));
si = stepinfo(ss(Ami, B*P.Ki(1), [1 0], 0));
fprintf('Outer RM step: tr = %.3f s, ts = %.3f s, OS = %.2f %%\n', so.RiseTime, so.SettlingTime, so.Overshoot);
fprintf('Inner RM step: tr = %.3f s, ts = %.3f s, OS = %.2f %%\n', si.RiseTime, si.SettlingTime, si.Overshoot);
fprintf('Po = %s, Pi = %s\n', mat2str(P.Po, 4), mat2str(P.Pi, 4));

%% Linearised cascade about hover, x-axis (pitch); small-angle model
%  Proxy omits rotational drag and treats torque lag as first-order.
%  xdd = g*theta - (cd/m) xd, theta_dd = (J0/J)*alpha_act, alpha_act = alpha/(tau_m s+1)
s = tf('s');
g = P.g; tm = P.tau_m;
Gm = 1/(tm*s + 1);
lin = @(jsc, tmm) local_loop(P, jsc, tmm);
[Lo, Tcl, Li] = lin(1, tm);
[Gmo, Pmo, ~, Wpo] = margin(Lo);
[Gmi, Pmi, ~, Wpi] = margin(Li);
fprintf('Inner loop (broken at alpha): GM = %.2f dB, PM = %.2f deg at %.2f rad/s, delay margin = %.1f ms\n', ...
    20*log10(Gmi), Pmi, Wpi, 1e3*deg2rad(Pmi)/Wpi);
fprintf('Outer loop (broken at u):     GM = %.2f dB, PM = %.2f deg at %.2f rad/s, delay margin = %.1f ms\n', ...
    20*log10(Gmo), Pmo, Wpo, 1e3*deg2rad(Pmo)/Wpo);
pcl = pole(Tcl);
fprintf('Linear closed-loop poles (x-axis): %s\n', mat2str(sort(pcl).', 4));
Ms_o = norm(feedback(1, Lo), inf); Ms_i = norm(feedback(1, Li), inf);
fprintf('Sensitivity peaks: inner Ms = %.3f, outer Ms = %.3f\n', Ms_i, Ms_o);

% robustness range of the NOMINAL cascade (no adaptation)
jsc = linspace(0.2, 5, 97); stab_j = false(size(jsc));
for k = 1:numel(jsc), [~, T2] = lin(jsc(k), tm); stab_j(k) = isstable(T2); end
tms = linspace(0.005, 0.2, 79); stab_t = false(size(tms));
for k = 1:numel(tms), [~, T2] = lin(1, tms(k)); stab_t(k) = isstable(T2); end
fprintf('Nominal cascade stable for inertia scale in [%.2f, %.2f] (grid 0.2-5)\n', min(jsc(stab_j)), max(jsc(stab_j)));
fprintf('Nominal cascade stable for motor lag up to %.3f s (grid 5-200 ms)\n', max(tms(stab_t)));

%% Linear prediction vs nonlinear simulation (S6 step, LQR cascade)
S6 = scenario_def(6); [~, C] = setup_params();
o = sim_run(P, C(1), S6, 1);
[yl, tl] = step(Tcl, o.t);
yn = o.p(:,1) - o.p(1,1);                 % x step of 1 m
dev = max(abs(yn - yl));
fprintf('Linear vs nonlinear step (x, 1 m): max deviation = %.4f m (%.2f %%)\n', dev, 100*dev);
sl = stepinfo(yl, tl); sn = stepinfo(yn, o.t);
fprintf('  linear:    tr = %.3f s, ts = %.3f s, OS = %.2f %%\n', sl.RiseTime, sl.SettlingTime, sl.Overshoot);
fprintf('  nonlinear: tr = %.3f s, ts = %.3f s, OS = %.2f %%\n', sn.RiseTime, sn.SettlingTime, sn.Overshoot);

%% CRM and composite-learning conditions
lo_set = [2 5];
for l = lo_set
    fprintf('CRM l_o = %g: max Re eig(A_m - l I) = %.3f (Hurwitz), PA+A''P = -Q - 2lP\n', l, max(real(eig(Amo - l*eye(2)))));
end
fprintf('Composite step solved implicitly: (I + dt*g*kc*Q) W+ = ... (stable frozen PSD composite damping only)\n');

save('design_analysis.mat', 'Lo', 'Li', 'Tcl', 'Gmo', 'Pmo', 'Gmi', 'Pmi', 'Wpo', 'Wpi', 'Ms_o', 'Ms_i', ...
    'jsc', 'stab_j', 'tms', 'stab_t', 'yl', 'yn', 'tl', 'dev', 'sl', 'sn', 'so', 'si');

function [Lo, Tcl, Li] = local_loop(P, jsc, tm)
s = tf('s'); g = P.g;
Gm = 1/(tm*s + 1);
Gatt = Gm/jsc/s^2;                                % alpha_cmd -> theta
Ci = P.Ki(1) + P.Ki(2)*s;                         % alpha = -k1 e - k2 w
Li = minreal(Ci*Gatt);
Ti = minreal(P.Ki(1)*Gatt/(1 + Li));              % theta_d -> theta
Gx = minreal(Ti/(s*(s + P.cd(1)/P.m)));            % u (=g theta_d) -> x, with drag
Co = P.Ko(1) + P.Ko(2)*s;
Lo = minreal(Co*Gx);
Tcl = minreal(P.Ko(1)*Gx/(1 + Lo));               % x_d -> x (no feedforward)
end
