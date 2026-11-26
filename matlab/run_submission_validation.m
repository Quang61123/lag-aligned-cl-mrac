function folder=run_submission_validation()
% Source-only clean run; no historical MAT cache is copied or required.
here=fileparts(mfilename('fullpath'));
runroot=fullfile(here,'runs');if ~isfolder(runroot),mkdir(runroot);end
folder=fullfile(runroot,['submission_validation_' char(datetime('now','Format','yyyyMMdd_HHmmss'))]);
assert(~isfolder(folder),'Run folder already exists');mkdir(folder);
files=dir(fullfile(here,'*.m'));
for k=1:numel(files),copyfile(fullfile(here,files(k).name),fullfile(folder,files(k).name));end
assert(isfile(fullfile(folder,'clean_reproduction.m')),'Missing clean runner');
if isfile(fullfile(here,'docs','ACTIVITY_SELECTION_PROTOCOL.md')),copyfile(fullfile(here,'docs','ACTIVITY_SELECTION_PROTOCOL.md'),fullfile(folder,'PROTOCOL.md'));end
mkdir(fullfile(folder,'latex_output'));
fid=fopen(fullfile(folder,'review_latex_dir.m'),'w');assert(fid>=0);
fprintf(fid,'function folder=review_latex_dir()\nfolder=fullfile(fileparts(mfilename(''fullpath'')),''latex_output'');\nend\n');fclose(fid);
hashes=cell(numel(files),2);
for k=1:numel(files)
 hashes(k,:)={files(k).name,sha256_file(fullfile(folder,files(k).name))};
end
writetable(cell2table(hashes,'VariableNames',{'File','SHA256'}),fullfile(folder,'source_hashes.csv'));
old=pwd;cleanup=onCleanup(@()cd(old));cd(folder);
clean_reproduction();
fprintf('Complete clean results: %s\n',folder);
end
