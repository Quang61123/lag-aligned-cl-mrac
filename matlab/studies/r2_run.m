function r2_run(W, root, NW)
%R2_RUN  Run and collect R2_jobs.mat in an existing workspace W (built by r2_build).
cd(W); diary(fullfile(W,'r2.log')); fprintf('R2 RUN START %s\n', char(datetime('now')));
t = tic; queue_run(fullfile(W,'R2_jobs.mat'), NW); fprintf('R2 RUN %.1f s\n', toc(t));
R = agent_r4_qcollect(fullfile(W,'R2_jobs.mat')); z = load('R2_jobs.mat','jobs'); R.tag = {z.jobs(R.id).tag}';
R.seed = [z.jobs(R.id).seed]'; R.sc = arrayfun(@(j) j.S.id, z.jobs(R.id))';
writetable(R, 'R2_raw.csv'); fprintf('R2 rows %d of %d\n', height(R), numel(z.jobs));
out = fullfile(root,'results','followup_a'); copyfile('R2_raw.csv', out); copyfile('R2_E4_draws.csv', out);
fprintf('R2 COMPLETE %s\n', char(datetime('now'))); diary off; copyfile('r2.log', out);
end
