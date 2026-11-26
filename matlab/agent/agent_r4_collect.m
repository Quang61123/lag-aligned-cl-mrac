function [T, done, res] = agent_r4_collect(jobfile, n)
%AGENT_R4_COLLECT  Gather worker results (T: table without Wc_full).
[d, b] = fileparts(jobfile); res = {}; done = 0;
for k = 1:n
    f = fullfile(d, sprintf('%s_res_%02d.mat', b, k));
    if isfile(f), z = load(f); res = [res; z.res]; done = done + 1; end %#ok<AGROW>
end
T = table();
if ~isempty(res)
    ok = cellfun(@(r) ~isfield(r,'error'), res);
    if any(~ok), warning('%d jobs errored', sum(~ok)); end
    rr = res(ok); for i = 1:numel(rr), rr{i} = rmfield(rr{i}, 'Wc_full'); end
    T = struct2table(vertcat(rr{:})); T = sortrows(T, 'id');
end
end
