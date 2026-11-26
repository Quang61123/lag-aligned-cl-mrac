function jobs = cartesian_jobs(varargin)
%CARTESIAN_JOBS Cartesian product; first input varies fastest (combvec order).
g = cell(1,nargin); [g{:}] = ndgrid(varargin{:});
jobs = zeros(nargin,numel(g{1}));
for k=1:nargin, jobs(k,:) = g{k}(:)'; end
end
