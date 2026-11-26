function agent_r4_worker(jobfile, k, n)
%AGENT_R4_WORKER  Runs jobs k, k+n, k+2n, ... of jobfile; writes <jobfile>_res_k.mat.
z = load(jobfile, 'jobs'); jobs = z.jobs; idx = k:n:numel(jobs);
[d, b] = fileparts(jobfile); out = fullfile(d, sprintf('%s_res_%02d.mat', b, k)); tmp = [out '.part.mat'];
res = cell(numel(idx), 1); t0 = tic;
for q = 1:numel(idx)
    try
        res{q} = agent_r4_runjob(jobs(idx(q)));
    catch e
        res{q} = struct('id', jobs(idx(q)).id, 'error', e.message);
    end
    if mod(q, 10) == 0, save(tmp, 'res', 'q'); fid = fopen(fullfile(d, sprintf('%s_prog_%02d.txt', b, k)), 'w'); fprintf(fid, '%d/%d %.0fs\n', q, numel(idx), toc(t0)); fclose(fid); end
end
save(out, 'res'); if isfile(tmp), delete(tmp); end
end
