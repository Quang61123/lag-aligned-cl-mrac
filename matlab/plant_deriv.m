function dx = plant_deriv(x, Wc, t, P, sc)
%PLANT_DERIV  Nonlinear Newton-quaternion quadrotor model with motor lag.
%   x  = [p(3); v(3); q(4); w(3); Om(4)]   (17 states, q = [q0 q1 q2 q3])
%   Wc = commanded rotor speeds (4x1, rad/s)
%   sc = scenario vector (see scenario_def.m):
%        sc(1) mass scale, sc(2) inertia scale, sc(3) translational-drag rate,
%        sc(4) rotational-drag rate, sc(5:10,12) disturbance (dist_fun.m),
%        sc(11) constant translational-drag scale
p = x(1:3); v = x(4:6); q = x(7:10); w = x(11:13); Om = x(14:17); %#ok<NASGU>
m  = P.m*sc(1);
J  = P.J*sc(2);
cd = P.cd*sc(11)*(1 + sc(3)*t);
ca = P.ca*(1 + sc(4)*t);
[dF, dtau] = dist_fun(t, P, sc);

O2 = Om.^2;
T  = P.k*sum(O2);
tau = [P.l*P.k*(O2(4) - O2(2));
       P.l*P.k*(O2(3) - O2(1));
       P.b*(O2(1) - O2(2) + O2(3) - O2(4))];
Omr = Om(1) - Om(2) + Om(3) - Om(4);

q  = q/norm(q);
R  = quat2R(q);
dp = v;
dv = (R(:,3)*T - cd.*v + dF)/m - [0;0;P.g];
dq = 0.5*quatmul(q, [0; w]);
dw = J \ (tau - cross(w, J*w) - ca.*w - P.IM*cross(w,[0;0;1])*Omr + dtau);
Wsat = min(max(Wc, P.wmin), P.wmax);
dOm = (Wsat - Om)/P.tau_m;
dx = [dp; dv; dq; dw; dOm];
end
