function folder=run_guard_montecarlo()
here=fileparts(mfilename('fullpath'));
runroot=fullfile(here,'runs');if ~isfolder(runroot),mkdir(runroot);end
folder=fullfile(runroot,['guard_mc_' char(datetime('now','Format','yyyyMMdd_HHmmss'))]);assert(~isfolder(folder));mkdir(folder);
ff=dir(fullfile(here,'*.m'));for k=1:numel(ff),copyfile(fullfile(here,ff(k).name),folder);end
inputs={'gains.mat','guard_selected_controllers.mat','montecarlo_v2.mat'};hh=cell(3,2);
for k=1:3,p=fullfile(here,'artifacts',inputs{k});copyfile(p,folder);hh(k,:)={inputs{k},sha256_file(p)};end
writetable(cell2table(hh,'VariableNames',{'Input','SHA256'}),fullfile(folder,'reused_input_hashes.csv'));
fid=fopen(fullfile(folder,'review_latex_dir.m'),'w');fprintf(fid,'function folder=review_latex_dir()\nfolder=fullfile(fileparts(mfilename(''fullpath'')),''latex_output'');if ~isfolder(folder),mkdir(folder);end\nend\n');fclose(fid);
old=pwd;cl=onCleanup(@()cd(old));cd(folder);guard_montecarlo();guard_mc_exports();fprintf('Results: %s\n',folder);
end
