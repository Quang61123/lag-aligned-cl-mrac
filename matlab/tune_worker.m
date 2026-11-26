function tune_worker(cid, k, K)
%TUNE_WORKER  Evaluates the configurations k:K:end of the tuning grid of
%   controller cid in a separate MATLAB process (optional speed-up of
%   controller_design.m; results are identical to the serial loop).
[P, C] = setup_params();
if exist('b1_nets.mat', 'file'), load('b1_nets.mat', 'B1'); P.B1 = B1; end
So = scenario_def(7); base = sim_run(P, C(1), So, 1); budget = 1.05*base.dWrms;
if cid == 3
    cfg = [nan(5,4) [0 0.01 0.05 0.2 0.5]'];
else
    cfg = tune_grid(C(cid));
end
todo = 1:size(cfg,1);
if exist('tuning_ckpt.mat', 'file')                 % skip rows already evaluated
    T0 = load('tuning_ckpt.mat'); fn = strrep(C(cid).name, '-', '_');
    if isfield(T0.tune, fn)
        old = T0.tune.(fn).cfg;
        done = arrayfun(@(n) any(all(abs(old - cfg(n,:)) < 1e-12, 2)), 1:size(cfg,1));
        todo = find(~done);
    end
end
idx = todo(k:K:end); J = inf(numel(idx),1); act = J;
for n = 1:numel(idx)
    [J(n), act(n)] = tune_eval(P, C(cid), cfg(idx(n),:), So, [2 3 4], budget);
end
save(sprintf('tune_part_%d_%d.mat', cid, k), 'idx', 'J', 'act', 'cfg');
end
