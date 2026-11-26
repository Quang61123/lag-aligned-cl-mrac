function [T, nres, res] = agent_r4_qcollect(jobfile)
%AGENT_R4_QCOLLECT  Results of agent_r4_qworker as a table (Wc_full kept only in res).
[d, b] = fileparts(jobfile); Q = fullfile(d, [b '_q']); f = dir(fullfile(Q, 'res_*.mat')); res = cell(numel(f), 1);
for k = 1:numel(f), z = load(fullfile(Q, f(k).name)); res{k} = z.r; end
nres = numel(res); T = table();
if nres
    ok = cellfun(@(r) ~isfield(r, 'error'), res); if any(~ok), warning('%d jobs errored', sum(~ok)); end
    rr = res(ok); for i = 1:numel(rr), rr{i} = rmfield(rr{i}, intersect(fieldnames(rr{i}), {'Wc_full','worker'})); end
    T = sortrows(struct2table(vertcat(rr{:})), 'id');
end
end
