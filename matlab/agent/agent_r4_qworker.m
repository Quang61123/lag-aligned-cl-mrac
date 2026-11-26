function agent_r4_qworker(jobfile, wid)
%AGENT_R4_QWORKER  Queue worker: claims jobs of jobfile one at a time with an atomic mkdir
%   lock (<jobfile>_q/claim_<id>) and writes <jobfile>_q/res_<id>.mat. Any number of
%   workers can be started at any time; collect with agent_r4_qcollect.
z = load(jobfile, 'jobs'); jobs = z.jobs; [d, b] = fileparts(jobfile); Q = fullfile(d, [b '_q']);
if ~isfolder(Q), mkdir(Q); end
for i = 1:numel(jobs)
    if isfile(fullfile(Q, sprintf('res_%05d.mat', i))), continue; end
    [ok, msg] = mkdir(Q, sprintf('claim_%05d', i)); %#ok<ASGLU>
    if ~ok || ~isempty(msg), continue; end           % already claimed by another worker
    try, r = agent_r4_runjob(jobs(i)); catch e, r = struct('id', jobs(i).id, 'error', e.message); end %#ok<NOPRT>
    r.worker = wid; save(fullfile(Q, sprintf('res_%05d.mat', i)), 'r');
end
end
