function stageD1_driver(root, NW)
% root: repository root (matlab/ layout) whose artifacts hold the Stage A/B outputs; NW: number of workers.
% Stage D part 1: study workspace, regression, E1 build/run/analyze + python.
% Stops before the E1 guard so the pre-specified scenario rule can be checked.
old = pwd; c = onCleanup(@() cd(old)); addpath(fileparts(mfilename('fullpath')));
R = root; C = fullfile(R,'matlab'); if ~isfolder(C), C = fullfile(R,'Code'); end
addpath(C); addpath(fullfile(C,'agent'));
W = agent_r4_setup(R);
rmpath(fullfile(C,'agent')); rmpath(C);
fid = fopen(fullfile(root,'stageD_workspace.txt'),'w'); fprintf(fid,'%s\n',W); fclose(fid);
cd(W); diary(fullfile(W,'stageD1.log'));
copyfile(fullfile(C,'artifacts','filter_ablation.csv'), W);
if isempty(gcp('nocreate')), cl = parcluster('Processes'); cl.NumWorkers = max(cl.NumWorkers, NW); parpool(cl, NW); end
py = getenv('CLMRAC_PYTHON'); if isempty(py), py = 'python'; end
step('agent_r4_regression', @() agent_r4_regression());
step('E1 build', @() agent_r4_E1('build'));
step('E1 run', @() parfor_run(fullfile(W,'E1_jobs.mat'), NW));
step('E1 analyze', @() agent_r4_E1('analyze', NW));
mkdir(fullfile(W,'E1'));
step('E1 python', @() runpy(sprintf('"%s" -I "%s" "%s" "%s" "%s" "%s"', py, fullfile(C,'agent','agent_r4_E1_analysis.py'), ...
    W, fullfile(W,'agent_grids.csv'), fullfile(W,'filter_ablation.csv'), fullfile(W,'E1'))));
fprintf('STAGED1 COMPLETE %s\n', char(datetime('now'))); diary off;
end

function runpy(cmd)
[s, out] = system(cmd); disp(out); assert(s == 0, 'python failed');
end

function step(name, f)
fprintf('STEP START %s %s\n', name, char(datetime('now'))); t = tic;
try
    f(); s = toc(t);
    fid = fopen('stageD_status.tsv','a'); fprintf(fid,'%s\tPASS\t%.1f\t%s\n',name,s,char(datetime('now'))); fclose(fid);
catch ME
    fid = fopen('stageD_status.tsv','a'); fprintf(fid,'%s\tFAIL\t%s\n',name,ME.message); fclose(fid);
    disp(getReport(ME,'extended')); diary off; rethrow(ME);
end
fprintf('STEP END %s %.1f s\n', name, s);
end
