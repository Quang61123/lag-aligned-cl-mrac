function r2_driver(root, NW)
% root: repository root; NW: number of workers.
%R2_DRIVER  Follow-up MATLAB runs: mis-specified motor constant, 40-seed guard, L1 near the budget.
old = pwd; c = onCleanup(@() cd(old));
here = fileparts(mfilename('fullpath'));
addpath(fullfile(root,'matlab')); addpath(fullfile(root,'matlab','agent'));
W = agent_r4_setup(root);
rmpath(fullfile(root,'matlab','agent')); rmpath(fullfile(root,'matlab'));
A = fullfile(root,'results');
copyfile(fullfile(A,'studies','E3','E3_guard_candidates.csv'), W);
copyfile(fullfile(A,'studies','E3','E3_raw_all.csv'), W);
copyfile(fullfile(here,'r2_build.m'), W); copyfile(fullfile(here,'queue_run.m'), W);
fid = fopen(fullfile(here,'r2_workspace.txt'),'w'); fprintf(fid,'%s\n',W); fclose(fid);
cd(W); diary(fullfile(W,'r2.log')); fprintf('R2 START %s  W=%s\n', char(datetime('now')), W);
r2_build();
t = tic; queue_run(fullfile(W,'R2_jobs.mat'), NW); fprintf('R2 RUN %.1f s\n', toc(t));
R = agent_r4_qcollect(fullfile(W,'R2_jobs.mat')); z = load('R2_jobs.mat','jobs'); R.tag = {z.jobs(R.id).tag}';
R.seed = [z.jobs(R.id).seed]'; R.sc = arrayfun(@(j) j.S.id, z.jobs(R.id))';
writetable(R, 'R2_raw.csv'); fprintf('R2 rows %d of %d\n', height(R), numel(z.jobs));
out = fullfile(A,'followup_a'); copyfile('R2_raw.csv', out); copyfile('R2_E4_draws.csv', out); copyfile('r2.log', out);
fprintf('R2 COMPLETE %s\n', char(datetime('now'))); diary off;
end
