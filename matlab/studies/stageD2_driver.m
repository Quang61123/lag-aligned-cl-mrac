function stageD2_driver(root, W, NW)
% Stage D part 2, in the existing study workspace W:
% E1 guard/validation, E3 (all stages), E1 final, E3 s10diag, E2 build/run/export,
% R5 build and E4 build. Stops BEFORE running E4/R5 so the E4 profile list can be fixed first.
old = pwd; c = onCleanup(@() cd(old)); addpath(fileparts(mfilename('fullpath'))); %#ok<NASGU> root kept for call compatibility cd(W); diary(fullfile(W,'stageD2.log'));
f = @(n) fullfile(W, n);
step('E1 guard build', @() agent_r4_E1('guard'));
step('E1 guard run',   @() queue_run(f('E1g_jobs.mat'), NW));
step('E1 gselect',     @() agent_r4_E1('gselect'));
step('E1 val run',     @() queue_run(f('E1v_jobs.mat'), NW));
step('E3 build1',  @() agent_r4_E3('build1', NW));
step('E3a run',    @() queue_run(f('E3a_jobs.mat'), NW));
step('E3 select1', @() agent_r4_E3('select1', NW));
step('E3 build2',  @() agent_r4_E3('build2', NW));
step('E3b run',    @() queue_run(f('E3b_jobs.mat'), NW));
step('E3 select2', @() agent_r4_E3('select2', NW));
step('E3 build3',  @() agent_r4_E3('build3', NW));
if isfile(f('E3c_jobs.mat')), step('E3c run', @() queue_run(f('E3c_jobs.mat'), NW)); end
step('E3 final',   @() agent_r4_E3('final', NW));
step('E1 final',   @() agent_r4_E1('final'));
step('E3 s10diag INDI',   @() agent_r4_E3_s10diag('INDI'), true);
step('E3 s10diag CLBoth', @() agent_r4_E3_s10diag('CLBoth'), true);
step('E2 build',  @() agent_r4_E2('build'));
step('E2 run',    @() queue_run(f('E2_jobs.mat'), NW));
step('E2 export', @() agent_r4_E2('export'));
step('R5 build',  @() agent_r4_R5('build'));
step('E4 build',  @() agent_r4_E4('build'));
fprintf('STAGED2 COMPLETE (E4/R5 not run) %s\n', char(datetime('now'))); diary off;
end

function step(name, f, soft)
if nargin < 3, soft = false; end
fprintf('STEP START %s %s\n', name, char(datetime('now'))); t = tic;
try
    f(); s = toc(t);
    fid = fopen('stageD_status.tsv','a'); fprintf(fid,'%s\tPASS\t%.1f\t%s\n',name,s,char(datetime('now'))); fclose(fid);
    fprintf('STEP END %s %.1f s\n', name, s);
catch ME
    fid = fopen('stageD_status.tsv','a'); fprintf(fid,'%s\tFAIL\t%s\n',name,ME.message); fclose(fid);
    disp(getReport(ME,'extended'));
    if ~soft, diary off; rethrow(ME); end
end
end
