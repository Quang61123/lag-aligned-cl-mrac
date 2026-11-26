function stageB2_driver()
% Stage B part 2: grid refinement (agent_refine_round1) and evaluation.
diary('stageB2.log');
steps = {'agent_refine_round1','agent_stage_eval'};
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
fprintf('STAGEB2 COMPLETE %s\n', char(datetime('now'))); diary off;
end
