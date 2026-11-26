function W=agent_setup(code,agentdir)
%AGENT_SETUP  Fresh working folder (local temp) with current sources, study sources and
%   the archived artifacts that the study stages read.  Returns the folder.
W=fullfile(tempdir,['clmrac_compare_' char(datetime('now','Format','yyyyMMdd_HHmmss'))]); mkdir(W);
ff=dir(fullfile(code,'*.m')); for k=1:numel(ff), copyfile(fullfile(code,ff(k).name),W); end
ff=dir(fullfile(agentdir,'*.m')); for k=1:numel(ff), copyfile(fullfile(agentdir,ff(k).name),W); end  % overrides ctrl_step.m
in={'gains.mat','extended_controllers.mat','predictor_grid.mat','geometric_dob_grid.csv','geo_followup_grid.csv', ...
    'montecarlo_v2.mat','guard_selected_controllers.mat','guard_benchmark.csv','extended_benchmark.csv', ...
    's7_multiseed.csv','s7_multiseed_summary.csv','guard_montecarlo.csv','extended_montecarlo.csv','followup_montecarlo.csv', ...
    'guard_validation.csv','sweep_ts.csv'};
h=cell(0,2);
for k=1:numel(in), p=fullfile(code,'artifacts',in{k}); if isfile(p), copyfile(p,W); h(end+1,:)={in{k},sha256_file(p)}; end, end %#ok<AGROW>
writetable(cell2table(h,'VariableNames',{'Input','SHA256'}),fullfile(W,'agent_input_hashes.csv'));
fid=fopen(fullfile(W,'review_latex_dir.m'),'w');fprintf(fid,'function folder=review_latex_dir()\nfolder=fullfile(fileparts(mfilename(''fullpath'')),''latex_output'');if ~isfolder(folder),mkdir(folder);end\nend\n');fclose(fid);
end
