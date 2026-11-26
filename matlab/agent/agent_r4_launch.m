function agent_r4_launch(jobfile, n, flags)
%AGENT_R4_LAUNCH  Start n independent MATLAB -batch workers (no Parallel Computing
%   Toolbox needed) on jobfile in the current folder.
if nargin < 3, flags = '-nojvm'; end
exe = fullfile(matlabroot, 'bin', 'matlab.exe'); W = pwd;
for k = 1:n
    cmd = sprintf('start "r4w%d" /min "%s" %s -batch "cd(''%s''); agent_r4_worker(''%s'',%d,%d); exit"', k, exe, flags, W, jobfile, k, n);
    system(cmd);
end
end
