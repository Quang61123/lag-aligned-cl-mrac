function report=check_package()
% Read-only integrity check of kernels and reference artifacts.
here=fileparts(mfilename('fullpath'));K=readtable(fullfile(here,'docs','numeric_kernel_sha256.csv'),'TextType','string');
for n=1:height(K)
 assert(strcmp(sha256_file(fullfile(here,K.File(n))),K.SHA256(n)),'Numerical kernel changed: %s',K.File(n));
end
F=readtable(fullfile(here,'docs','artifact_sha256.csv'),'TextType','string');
for n=1:height(F)
 assert(strcmp(sha256_file(fullfile(here,'artifacts',F.File(n))),F.SHA256(n)),'Artifact changed: %s',F.File(n));
end
report=struct('Kernels',height(K),'Artifacts',height(F),'Passed',true);disp(report);
end
