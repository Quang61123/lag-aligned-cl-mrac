%CONTROLLER_DESIGN  Controller design and tuning. Saves gains.mat.
%   1) nominal LQR gains and reference models (common specification)
%   2) equal-budget tuning of the adaptation gains of every adaptive
%      controller (grid search, same cost, same noise-activity budget);
%      the baseline B1 (Madebo et al. 2024) is reconstructed by train_b1.m
%      with the tuned conventional MRAC as teacher
clear; clc;
[P, C] = setup_params();
fprintf('Outer LQR gain Ko = [%.4f %.4f], inner Ki = [%.4f %.4f]\n', P.Ko, P.Ki);
A = [0 1; 0 0]; B = [0; 1];
fprintf('Outer reference-model poles: %s\n', mat2str(eig(A-B*P.Ko).', 4));
fprintf('Inner reference-model poles: %s\n', mat2str(eig(A-B*P.Ki).', 4));

%% ---------------- 3) Equal-budget tuning of adaptation gains ----------------
% Cost J: mean 3-D RMSE (t > 5 s) over the design scenarios S2, S3, S4.
% Constraint: noise-induced rotor-command activity in hover (S7, dWrms) must
% not exceed 1.05 x that of the nominal LQR cascade (actuator-noise budget).
% Every adaptive controller is tuned on the same grid of its own free
% parameters (tune_grid.m): gamma_o in {5,...,5120} (gamma_i = 10 gamma_o);
% CRM gain l_o in {0,5} (l_i = 5 l_o) for the NN variants; kc in
% {0.25,0.5,1} and lambda in {0.5,2} for the composite variants; mu in
% {0,0.01,0.05,0.2,0.5} for B1.
So = scenario_def(7);
base = sim_run(P, C(1), So, 1); budget = 1.05*base.dWrms;
fprintf('Noise-activity budget: dWrms <= %.3f rad/s (LQR %.3f)\n', budget, base.dWrms);
design_sc = [2 3 4];
tune = struct(); ck = 'tuning_ckpt.mat';
if exist(ck, 'file'), load(ck, 'tune'); end
for c = [2 4 5 6 7 3]
    if c == 4 && isempty(P.B1)   % B1 is trained with the tuned MRAC as teacher
        P.B1 = train_b1(P, C(2));
    end
    fn = strrep(C(c).name, '-', '_');
    if c == 3, cfg = [nan(5,4) [0 0.01 0.05 0.2 0.5]']; else, cfg = tune_grid(C(c)); end
    if ~isfield(tune, fn) || ~isequaln(tune.(fn).cfg, cfg)
        nc = size(cfg,1); J = inf(nc,1); act = inf(nc,1);
        if isfield(tune, fn)                               % reuse rows of a smaller grid
            Told = tune.(fn);
            for n = 1:nc
                k = find(all(abs(Told.cfg - cfg(n,:)) < 1e-12 | (isnan(Told.cfg) & isnan(cfg(n,:))), 2), 1);
                if ~isempty(k), J(n) = Told.J(k); act(n) = Told.act(k); end
            end
            if isfield(Told, 'J24'), tune.(fn).J24 = Told.J24; end
        end
        parts = dir(sprintf('tune_part_%d_*.mat', c));    % optional parallel parts
        for f = 1:numel(parts)                             % (tune_worker.m)
            S = load(parts(f).name);
            if isequaln(S.cfg, cfg), J(S.idx) = S.J; act(S.idx) = S.act; end
        end
        idx=find(isinf(act)); Jn=inf(numel(idx),1); An=Jn; Cn=C(c);
        parfor z=1:numel(idx)
            [Jn(z),An(z)]=tune_eval(P,Cn,cfg(idx(z),:),So,design_sc,budget);
        end
        J(idx)=Jn; act(idx)=An;
        [best, nb] = min(J);
        tn = struct('cfg', cfg, 'J', J, 'act', act, 'best', cfg(nb,:), 'Jbest', best);
        if isfield(tune, fn) && isfield(tune.(fn), 'J24'), tn.J24 = tune.(fn).J24; end
        tune.(fn) = tn;
        save(ck, 'tune');
    end
    T = tune.(fn); nb = find(T.J == T.Jbest, 1);
    for n = 1:size(T.cfg,1)
        fprintf('  %-9s g=%4g l=%g kc=%3.1f lam=%3.1f mu=%g  J=%.4f  dWrms=%.3f\n', C(c).name, ...
            T.cfg(n,1:4), T.cfg(n,end)*(c==3), T.J(n), T.act(n));
    end
    cf = T.cfg(nb,:);
    if c == 3
        if ~isfinite(T.Jbest) && ~isfield(T, 'J24')
            % B1 fails at least one design scenario for every rate: select mu on
            % the scenarios it survives (S2, S4) and report the failure
            J24 = inf(size(T.J));
            for n = 1:numel(J24)
                J24(n) = tune_eval(P, C(c), T.cfg(n,:), So, [2 4], inf);
            end
            tune.B1.J24 = J24; save(ck, 'tune'); T = tune.B1;
        end
        if isfield(T, 'J24'), [~, nb] = min(T.J24); cf = T.cfg(nb,:);
            fprintf('   B1 fails a design scenario for all mu; mu selected on S2+S4: %s\n', mat2str(T.J24', 4));
        end
        C(c).mu_o = cf(5); C(c).mu_i = cf(5);
        fprintf('>> B1: mu = %g  J=%.4f\n', cf(5), T.Jbest);
    else
        C(c).go = cf(1); C(c).gi = 10*cf(1); C(c).lo = cf(2); C(c).li = 5*cf(2);
        C(c).kco = cf(3); C(c).kci = cf(3); C(c).lam = cf(4);
        fprintf('>> %s: gamma_o=%g gamma_i=%g l_o=%g kc=%g lambda=%g  J=%.4f\n', C(c).name, ...
            C(c).go, C(c).gi, C(c).lo, C(c).kco, C(c).lam, T.Jbest);
    end
end
P.budget = budget; P.tune = tune;
save('gains.mat', 'P', 'C');
fprintf('Saved gains.mat\n');
