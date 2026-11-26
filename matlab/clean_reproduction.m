function clean_reproduction()
here=fileparts(mfilename('fullpath')); cd(here); diary('clean_reproduction.log');
freeze_guard_rule();rng(1,'twister'); fprintf('START %s\n',char(datetime('now')));
v=ver; save('environment.mat','v'); writetable(struct2table(v),'environment.csv');
assert(~isfile('gains.mat') && ~isfile('tuning_ckpt.mat') && ~isfile('b1_nets.mat'),'Clean input required');
if isempty(gcp('nocreate')), parpool('Processes',min(6,feature('numcores'))); end
stages={'control_design','controller_design','simulation','montecarlo_v2','sweep_taum', ...
 'gain_tradeoff','sweep_ts','pareto_budget','filter_ablation','timing_test', ...
 'create_simulink_model','validate_simulink','make_figures','make_tables','submission_experiments','submission_tables','review_improvements','review_exports','review_robust_selection','review_robust_exports','review_guard_selection','review_guard_exports','guard_montecarlo','guard_mc_exports','unified_table_exports','unified_figures'};
for k=1:numel(stages)
 name=stages{k}; fprintf('STAGE START %s %s\n',name,char(datetime('now'))); tic;
 try
  stage(name); seconds=toc;
  fid=fopen('stage_status.tsv','a'); fprintf(fid,'%s\tPASS\t%.3f\t%s\n',name,seconds,char(datetime('now'))); fclose(fid);
 catch ME
  fid=fopen('stage_status.tsv','a'); fprintf(fid,'%s\tFAIL\t%s\n',name,ME.message); fclose(fid);
  disp(getReport(ME,'extended')); diary off; rethrow(ME)
 end
 fprintf('STAGE END %s %.1f s\n',name,seconds);
end
final_integrity_check();
fprintf('COMPLETE %s\n',char(datetime('now'))); diary off;
end
function stage(name)
eval(name);
end
