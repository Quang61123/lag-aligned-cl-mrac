function export_port_reference()
%EXPORT_PORT_REFERENCE  Step-by-step reference sequence for the C++ port check.
%   Runs the archived GUARD-both (CL-Both guarded) and LQR controllers on S5
%   (noise, parametric error, disturbances) for 4 s with seed 6001 and writes
%   y, ref, Wc for every controller step. Uses only repository functions.
here = fileparts(mfilename('fullpath'));
code = fullfile(here, '..', '..', 'Code'); addpath(code);
s = load(fullfile(code, 'artifacts', 'guard_selected_controllers.mat'));
P = s.P; Cb = s.selected(strcmp({s.selected.name}, 'GUARD-both'));
g = load(fullfile(code, 'artifacts', 'gains.mat')); Cl = g.C(1);
S = scenario_def(5); Tend = 4; N = round(Tend/P.dt);
outdir = fullfile(here, '..', 'port_check'); if ~exist(outdir, 'dir'), mkdir(outdir); end
names = {'lqr', 'clboth'}; Cs = {Cl, Cb};
for c = 1:2
    C = Cs{c}; x = init_state(P, S); xc = ctrl_init(P, C, S);
    nz = noise_seq(P, S, 6001, N); D = zeros(N, 1+13+10+4);
    for k = 0:N-1
        t = k*P.dt; [pd, vd, ad, psid] = traj_ref(t, S.traj);
        y = measure(x, nz(:, k+1)); ref = [pd; vd; ad; psid];
        [Wc, xc] = ctrl_step(xc, y, ref, P, C);
        D(k+1, :) = [t, y', ref', Wc'];
        f = @(xx) plant_deriv(xx, Wc, t, P, S.sc);
        k1 = f(x); k2 = f(x + P.dt/2*k1); k3 = f(x + P.dt/2*k2); k4 = f(x + P.dt*k3);
        x = x + P.dt/6*(k1 + 2*k2 + 2*k3 + k4); x(7:10) = x(7:10)/norm(x(7:10));
    end
    writematrix(D, fullfile(outdir, ['ref_' names{c} '.csv']));
end
% parameters needed by the port
fid = fopen(fullfile(outdir, 'params.txt'), 'w');
fprintf(fid, 'm0 %.17g\ng %.17g\nk %.17g\nb %.17g\nl %.17g\nwmax %.17g\ntau_m0 %.17g\ndt %.17g\ntilt_max %.17g\n', ...
    P.m0, P.g, P.k, P.b, P.l, P.wmax, P.tau_m0, P.dt, P.tilt_max);
fprintf(fid, 'J0 %.17g %.17g %.17g\n', diag(P.J0));
fprintf(fid, 'Ko %.17g %.17g\nKi %.17g %.17g\n', P.Ko, P.Ki);
fprintf(fid, 'Po12 %.17g\nPo22 %.17g\nPi12 %.17g\nPi22 %.17g\n', P.Po(1,2), P.Po(2,2), P.Pi(1,2), P.Pi(2,2));
fprintf(fid, 'vs %.17g\nas %.17g\nws %.17g\nals %.17g\nrbf_w %.17g\n', P.vs, P.as, P.ws, P.als, P.rbf_w);
fprintf(fid, 'go %.17g\ngi %.17g\nkco %.17g\nkci %.17g\nlam %.17g\ntauf %.17g\nWmax_o %.17g\nWmax_i %.17g\nlo %.17g\nli %.17g\n', ...
    Cb.go, Cb.gi, Cb.kco, Cb.kci, Cb.lam, Cb.tauf, Cb.Wmax_o, Cb.Wmax_i, Cb.lo, Cb.li);
fprintf(fid, 'mask_o %s\nmask_i %s\n', mat2str(Cb.mask_o'), mat2str(Cb.mask_i'));
fprintf(fid, 'lqr_type %d budget %.17g\n', Cl.type, P.budget);
fclose(fid);
fprintf('LQR name=%s type=%d; CL-Both=%s\n', Cl.name, Cl.type, Cb.name);
end
