function folder=run_review_improvements()
% Additional validation of existing verified gains and MC draws, not fresh training.
here=fileparts(mfilename('fullpath'));
runroot=fullfile(here,'runs');if ~isfolder(runroot),mkdir(runroot);end
folder=fullfile(runroot,['review_improvements_' char(datetime('now','Format','yyyyMMdd_HHmmss'))]);
assert(~isfolder(folder),'Existing run must not be overwritten');mkdir(folder);
files=dir(fullfile(here,'*.m'));
for k=1:numel(files),copyfile(fullfile(here,files(k).name),fullfile(folder,files(k).name));end
inputs={'gains.mat','extended_controllers.mat','extended_montecarlo.mat','extended_benchmark.mat','geometric_dob_design.mat','montecarlo_v2.mat','predictor_same_gain.csv','predictor_grid.mat'};
hh=cell(numel(inputs),2);
for k=1:numel(inputs)
 src=fullfile(here,'artifacts',inputs{k});assert(isfile(src),'Run source-only reproduction first: missing %s',src);
 copyfile(src,fullfile(folder,inputs{k}));hh(k,:)={inputs{k},sha256_file(src)};
end
writetable(cell2table(hh,'VariableNames',{'ReusedInput','SHA256'}),fullfile(folder,'reused_input_hashes.csv'));
fid=fopen(fullfile(folder,'review_latex_dir.m'),'w');assert(fid>=0);
fprintf(fid,'function folder=review_latex_dir()\nfolder=fullfile(fileparts(mfilename(''fullpath'')),''latex_output'');\nend\n');fclose(fid);
old=pwd;cleanup=onCleanup(@()cd(old));cd(folder);
freeze_guard_rule();fs=dir('*.m');hh=cell(numel(fs),2);for k=1:numel(fs),hh(k,:)={fs(k).name,sha256_file(fs(k).name)};end;writetable(cell2table(hh,'VariableNames',{'File','SHA256'}),'source_hashes.csv');review_improvements();review_exports();review_robust_selection();review_robust_exports();review_guard_selection();review_guard_exports();
fprintf('Additional fixed-input results: %s\n',folder);
end
