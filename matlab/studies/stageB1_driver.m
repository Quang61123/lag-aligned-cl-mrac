function stageB1_driver(root)
% Stage B part 1: comparator workspace fed from Stage A outputs.
% root = repository root; matlab/artifacts holds the Stage A outputs.
old = pwd; c = onCleanup(@() cd(old));
C = fullfile(root,'matlab'); addpath(C); addpath(fullfile(C,'agent'));
W = agent_setup(C, fullfile(C,'agent'));
fid = fopen(fullfile(root,'stageB_workspace.txt'),'w'); fprintf(fid,'%s\n',W); fclose(fid);
rmpath(fullfile(C,'agent')); rmpath(C);
cd(W); diary(fullfile(W,'stageB1.log'));
v = ver; save('environment_stageB.mat','v');
steps = {'agent_regression','agent_stage_excitation','agent_stage_linear','agent_stage_grids'};
for k = 1:numel(steps)
    fprintf('STEP START %s %s\n', steps{k}, char(datetime('now'))); t = tic;
    try
        feval(steps{k}); s = toc(t);
        fid = fopen('stageB_status.tsv','a'); fprintf(fid,'%s\tPASS\t%.1f\t%s\n',steps{k},s,char(datetime('now'))); fclose(fid);
    catch ME
        fid = fopen('stageB_status.tsv','a'); fprintf(fid,'%s\tFAIL\t%s\n',steps{k},ME.message); fclose(fid);
        disp(getReport(ME,'extended')); diary off; rethrow(ME);
    end
    fprintf('STEP END %s %.1f s\n', steps{k}, s);
end
fprintf('STAGEB1 COMPLETE %s\n', char(datetime('now'))); diary off;
end
