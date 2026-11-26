function x = init_state(P, S)
%INIT_STATE  Hover at S.p0 with rotors at the hover speed of the TRUE mass.
[~,~,~,psi0] = traj_ref(0, S.traj);
q0 = [cos(psi0/2); 0; 0; sin(psi0/2)];
Wh = sqrt(P.m*S.sc(1)*P.g/(4*P.k));
x = [S.p0; zeros(3,1); q0; zeros(3,1); Wh*ones(4,1)];
end
