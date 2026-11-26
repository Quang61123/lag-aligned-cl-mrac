function [dF, dtau] = dist_fun(t, P, sc)
%DIST_FUN  External disturbances (identical for all controllers).
%   Force in the world frame (N), torque in the body frame (N m).
%   sc(5)  on/off,  sc(6) amplitude scale,  sc(7) fast frequency (rad/s),
%   sc(8)  slow frequency (rad/s),  sc(9) gust time (s),  sc(10) gust sign,
%   sc(12) phase of the fast component (rad).
%   Defaults (design scenarios): 1, 3, 0.03, 10, +1, 0 - the fast and slow
%   components sin(3t), sin(0.03t) follow the baseline reference (Madebo et al. 2024); amplitudes and
%   the gust step are ASSUMED.
if sc(5) == 0
    dF = zeros(3,1); dtau = zeros(3,1); return
end
a = sc(6); wf = sc(7); ws = sc(8); ph = sc(12);
gust = sc(10)*double(t >= sc(9));
dF = a*P.dF_amp.*[ sin(ws*t) + 0.5*sin(wf*t + ph) + gust;
                   sin(ws*t) + 0.5*cos(wf*t + ph) - 0.5*gust;
                   0.5*sin(wf*t + ph) ];
dtau = a*P.dtau_amp.*[ sin(wf*t + ph) + 0.5*gust;
                       cos(wf*t + ph) - 0.5*gust;
                       sin(wf*t + ph) ];
end
