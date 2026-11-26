function folder=review_latex_dir()
folder=fullfile(fileparts(mfilename('fullpath')),'generated_latex');
if ~isfolder(folder),mkdir(folder);end
end
