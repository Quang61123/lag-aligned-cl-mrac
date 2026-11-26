function [P, C] = setup_params()
%SETUP_PARAMS  Specifications, nominal gains and controller configurations.
%   C(1) LQR       nominal cascade LQR (no adaptation)            - B2
%   C(2) MRAC      conventional MRAC (linear regressor, open-loop RM) - B3
%   C(3) B1        reconstructed baseline: FFNN-MRAC + RNN (Madebo 2024)
%   C(4) NN-MRAC   RBF-NN MRAC without composite term              - ablation A1
%   C(5) CL-ucmd   RBF-NN composite learning with the COMMANDED
%                  acceleration in the prediction error            - ablation A2
%   C(6) CL-att    RBF-NN composite learning with the acceleration
%                  realised by the measured attitude and the COMMANDED
%                  thrust/torque                                    - ablation A3
%   C(7) PROPOSED  RBF-NN composite learning with the accelerations realised
%                  by the measured attitude and the thrust/torque predicted
%                  by the nominal motor model (lag-aware effective input)
%   The CRM gain l (l = 0: open-loop reference model) is a tuning option of
%   NN-MRAC, CL-ucmd and PROPOSED.
P = design_specs();
P.tau_m0 = P.tau_m;                 % nominal motor time constant known to the controller
A = [0 1; 0 0]; B = [0; 1];
P.Ko = lqr(A, B, P.Qo, P.Ro);
P.Ki = lqr(A, B, P.Qi, P.Ri);
P.Po = lyap((A - B*P.Ko)', P.Lyap_Qo);
P.Pi = lyap((A - B*P.Ki)', P.Lyap_Qi);
M = [P.k P.k P.k P.k;
     0 -P.l*P.k 0 P.l*P.k;
     -P.l*P.k 0 P.l*P.k 0;
     P.b -P.b P.b -P.b];
P.M = M; P.Minv = inv(M);
[P.ix, P.nxc] = ctrl_index(P);
P.nn_sc = [1 2 3 0.5 3];          % B1 input normalisation (ASSUMED)
P.B1 = [];

base = struct('name','', 'type',2, 'mask_o',ones(P.no,1), 'mask_i',ones(P.ni,1), ...
    'lo',0, 'li',0, 'go',0, 'gi',0, 'kco',0, 'kci',0, 'lam',0.5, 'tauf',0.05, ...
    'Wmax_o',20, 'Wmax_i',60, 'mu_o',0, 'mu_i',0, 'B1thr',5e-4, 'ueff',1, 'kr',0, 'kri',0, 'rlim',5, 'motmod',0);
lin_o = [ones(P.nol,1); zeros(P.no-P.nol,1)];
lin_i = [ones(P.nil,1); zeros(P.ni-P.nil,1)];

C = repmat(base, 1, 7);
C(1).name = 'LQR';      C(1).type = 1;
C(2).name = 'MRAC';     C(2).mask_o = lin_o; C(2).mask_i = lin_i;
C(2).go = 20; C(2).gi = 200;
C(3).name = 'B1';       C(3).type = 3; C(3).mu_o = 0.05; C(3).mu_i = 0.05;
C(4).name = 'NN-MRAC';  C(4).lo = 5; C(4).li = 25; C(4).go = 20; C(4).gi = 200;
C(5).name = 'CL-ucmd';  C(5).lo = 5; C(5).li = 25; C(5).go = 20; C(5).gi = 200;
C(5).kco = 0.5; C(5).kci = 0.5; C(5).ueff = 0;
C(6).name = 'CL-att';   C(6).lo = 5; C(6).li = 25; C(6).go = 20; C(6).gi = 200;
C(6).kco = 0.5; C(6).kci = 0.5;
C(7) = C(6); C(7).name = 'PROPOSED'; C(7).motmod = 1;
end
