function parfor_run(jobfile, n)
%PARFOR_RUN  PCT replacement for agent_r4_launch(jobfile, n): runs the unchanged
%   agent_r4_worker(jobfile, k, n) for k = 1..n inside parfor. Same result files
%   (<jobfile>_res_kk.mat), same job split, each job has its own seed.
jobfile = char(jobfile); t = tic;
parfor k = 1:n
    agent_r4_worker(jobfile, k, n);
end
fprintf('PRUN %s n=%d %.1f s\n', jobfile, n, toc(t));
end
