function resume_validation(firstStage)
% Resume only a failed stage in this isolated clean run; do not rerun PASS stages.
if nargin<1,error('Specify first failed/incomplete stage from stage_status.tsv');end
cd(fileparts(mfilename('fullpath')));freeze_guard_rule();diary('resume_validation.log');
stages={'control_design','controller_design','simulation','montecarlo_v2','sweep_taum', ...
 'gain_tradeoff','sweep_ts','pareto_budget','filter_ablation','timing_test', ...
 'create_simulink_model','validate_simulink','make_figures','make_tables','submission_experiments','submission_tables','review_improvements','review_exports','review_robust_selection','review_robust_exports','review_guard_selection','review_guard_exports','guard_montecarlo','guard_mc_exports','unified_table_exports','unified_figures'};
idx=find(strcmp(stages,firstStage),1);assert(~isempty(idx),'Unknown stage');
if isempty(gcp('nocreate')),parpool('Processes',min(6,feature('numcores')));end
for k=idx:numel(stages)
 name=stages{k};fprintf('RESUME STAGE %s %s\n',name,char(datetime('now')));tic;
 try
  stage(name);elapsed=toc;fid=fopen('stage_status.tsv','a');
  fprintf(fid,'%s\tPASS\t%.3f\t%s\n',name,elapsed,char(datetime('now')));fclose(fid);
 catch ME
  fid=fopen('stage_status.tsv','a');fprintf(fid,'%s\tFAIL\t%s\n',name,ME.message);fclose(fid);
  disp(getReport(ME,'extended'));diary off;rethrow(ME)
 end
end
final_integrity_check();
fprintf('RESUME COMPLETE %s\n',char(datetime('now')));diary off;
end
function stage(name)
eval(name);
end
