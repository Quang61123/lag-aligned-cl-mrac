function xc = ctrl_init(P, C, S)
%CTRL_INIT  Initial controller state: reference models at the initial
%   prescribed noise-free initial state, filters at rest, NN weights zero (C.W0 is not implemented),
%   B1 networks at their offline-trained weights.
ix = P.ix; xc = zeros(P.nxc, 1);
[~,~,~,psi0] = traj_ref(0, S.traj);
xc(ix.zm(1):ix.zm(2)) = [S.p0; zeros(3,1)];
xc(ix.qm(1):ix.qm(2)) = [cos(psi0/2); 0; 0; sin(psi0/2)];
xc(ix.Omh(1):ix.Omh(2)) = sqrt(P.m0*P.g/(4*P.k))*ones(4,1);   % hover speed (nominal)
if isfield(C,'motmod') && C.motmod == 2, xc(ix.Omh(1):ix.Omh(2)) = [P.m0*P.g; 0; 0; 0]; end   % CL-LPF: [T_f; tau_f] at hover
if isfield(P, 'B1') && ~isempty(P.B1)
    xc(ix.B1o(1):ix.B1o(2)) = P.B1.tho;
    xc(ix.B1i(1):ix.B1i(2)) = P.B1.thi;
end
end
