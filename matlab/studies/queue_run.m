function queue_run(jobfile, n)
%QUEUE_RUN  Run the queue of jobfile with n independent "matlab -nojvm -batch" workers,
%   each executing the unchanged agent_r4_qworker(jobfile, k) (same mechanism as
%   agent_r4_qlaunch). The caller waits until every job has a result.
%   Sweep: if no new result appears for STALE seconds while results are missing, claims
%   without a result are removed and n fresh workers are started (max 6 relaunches).
%   Jobs are independent with their own seeds, so a re-run job gives the same result.
STALE = 300; jobfile = char(jobfile); t = tic; z = load(jobfile, 'jobs'); N = numel(z.jobs);
[d, b] = fileparts(jobfile); Q = fullfile(d, [b '_q']); if ~isfolder(Q), mkdir(Q); end
exe = fullfile(matlabroot, 'bin', 'matlab.exe'); wid = 0;
    function launch()
        for k = 1:n
            wid = wid + 1;
            system(sprintf('start "clmracq%d" /min "%s" -nojvm -batch "cd(''%s''); agent_r4_qworker(''%s'',%d); exit"', wid, exe, d, jobfile, wid));
        end
    end
    function c = nres()
        c = numel(dir(fullfile(Q, 'res_*.mat')));
    end
relaunch = 0;
if nres() >= N, fprintf('QRUN %s already complete (%d/%d)\n', b, nres(), N); return; end
launch(); last = nres(); tl = tic;
while true
    pause(15); c = nres();
    if c >= N, break; end
    if c > last, last = c; tl = tic; continue; end
    if toc(tl) > STALE
        relaunch = relaunch + 1; assert(relaunch <= 6, 'QRUN %s stalled at %d/%d', b, c, N);
        miss = [];
        for i = 1:N
            if ~isfile(fullfile(Q, sprintf('res_%05d.mat', i)))
                miss(end+1) = i; cdn = fullfile(Q, sprintf('claim_%05d', i)); if isfolder(cdn), rmdir(cdn); end %#ok<AGROW>
            end
        end
        fid = fopen(fullfile(d, 'queue_run_sweeps.log'), 'a');
        fprintf(fid, '%s %s stale %d/%d, re-queued %d jobs: %s\n', char(datetime('now')), b, c, N, numel(miss), mat2str(miss)); fclose(fid);
        launch(); tl = tic;
    end
end
pause(5);   % let the last workers finish writing and exit
fprintf('QRUN %s %d/%d results, %d relaunches, %.1f s\n', b, nres(), N, relaunch, toc(t));
end
