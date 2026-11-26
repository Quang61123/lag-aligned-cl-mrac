%TIMING_TEST  Execution time of one controller step (ctrl_step) per controller.
%   (a) interpreted MATLAB: median over a 5 s closed-loop run of S2;
%   (b) compiled C (MATLAB Coder MEX): N = 20000 steps executed inside one
%       MEX call (ctrl_loop.m), so that argument marshalling is excluded.
%   Desktop PC. Saves timing.csv.
clear; clc;
load('gains.mat', 'P', 'C');
S = scenario_def(2); N = 5000; Nm = 20000;
names = {C.name}; tm = nan(numel(C),1); tx = nan(numel(C),1);
havemex = false;
xc0 = ctrl_init(P, C(7), S); y0 = [S.p0 + [0.1;0.1;0.1]; 0.5*ones(3,1); 1; 0; 0; 0; 0.1*ones(3,1)];
[pd, vd, ad, psid] = traj_ref(10, S.traj); ref0 = [pd; vd; ad; psid];
try
    Cn = rmfield(C(7), 'name');
    cfg = coder.config('mex'); cfg.IntegrityChecks = false; cfg.ResponsivenessChecks = false;
    codegen('ctrl_loop', '-args', {xc0, y0, ref0, coder.Constant(P), coder.typeof(Cn), 0}, ...
        '-config', cfg, '-o', 'ctrl_loop_mex');
    havemex = true;
catch ME
    fprintf('MEX generation failed: %s\n', ME.message);
end
for c = 1:numel(C)
    x = init_state(P, S); xc = ctrl_init(P, C(c), S); t1 = zeros(N,1);
    for k = 1:N
        t = (k-1)*P.dt; [pd, vd, ad, psid] = traj_ref(t, S.traj); y = measure(x, zeros(12,1));
        ref = [pd; vd; ad; psid];
        tic; [Wc, xc] = ctrl_step(xc, y, ref, P, C(c)); t1(k) = toc;
        x = x + P.dt*plant_deriv(x, Wc, t, P, S.sc); x(7:10) = x(7:10)/norm(x(7:10));
    end
    tm(c) = 1e6*median(t1(100:end));
    if havemex && C(c).type ~= 3
        Cn = rmfield(C(c), 'name'); xcs = ctrl_init(P, C(c), S);
        ctrl_loop_mex(xcs, y0, ref0, P, Cn, 100);           % warm-up
        tt = zeros(5,1);
        for r = 1:5, tic; ctrl_loop_mex(xcs, y0, ref0, P, Cn, Nm); tt(r) = toc; end
        tx(c) = 1e6*min(tt)/Nm;
    end
end
T = table(names', tm, tx, 'VariableNames', {'Controller','MATLAB_us','MEX_us'}); disp(T);
writetable(T, 'timing.csv');
