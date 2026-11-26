function agent_r4_qlaunch(jobfile, wids)
%AGENT_R4_QLAUNCH  Start queue workers (ids wids) on jobfile in independent MATLAB processes.
exe = fullfile(matlabroot, 'bin', 'matlab.exe'); W = pwd;
for k = wids
    system(sprintf('start "r4q%d" /min "%s" -nojvm -batch "cd(''%s''); agent_r4_qworker(''%s'',%d); exit"', k, exe, W, jobfile, k));
end
end
