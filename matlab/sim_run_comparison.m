function o=sim_run_comparison(P,C,S,seed)
% Use for extended_controllers.mat, including independent geometric gains.
if nargin<4,seed=1;end
o=sim_run(comparison_params(P,C),C,S,seed);
end
