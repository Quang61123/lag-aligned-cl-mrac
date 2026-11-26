function stageD3_driver(root, W, NW)
% Stage D part 3: E4 run ONCE + export; R5 run + export.
% The E4 profile list is fixed before this run.
old = pwd; c = onCleanup(@() cd(old)); addpath(fileparts(mfilename('fullpath'))); %#ok<NASGU> root kept for call compatibility cd(W); diary(fullfile(W,'stageD3.log'));
f = @(n) fullfile(W, n);
assert(~isfolder(f('E4_jobs_q')), 'E4 already started once');
step('E4 run',    @() queue_run(f('E4_jobs.mat'), NW));
step('E4 export', @() agent_r4_E4('export'));
step('R5 run',    @() queue_run(f('R5_jobs.mat'), NW));
step('R5 export', @() agent_r4_R5('export'));
fprintf('STAGED3 COMPLETE %s\n', char(datetime('now'))); diary off;
end

function step(name, f)
fprintf('STEP START %s %s\n', name, char(datetime('now'))); t = tic;
try
    f(); s = toc(t);
    fid = fopen('stageD_status.tsv','a'); fprintf(fid,'%s\tPASS\t%.1f\t%s\n',name,s,char(datetime('now'))); fclose(fid);
    fprintf('STEP END %s %.1f s\n', name, s);
catch ME
    fid = fopen('stageD_status.tsv','a'); fprintf(fid,'%s\tFAIL\t%s\n',name,ME.message); fclose(fid);
    disp(getReport(ME,'extended')); diary off; rethrow(ME);
end
end
