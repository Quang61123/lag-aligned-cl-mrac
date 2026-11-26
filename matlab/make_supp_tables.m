function make_supp_tables()
% Statistical tables retain original numerical controller IDs.
submission_tables();
if isfile('robust_validation.mat'),review_robust_exports();end
if isfile('guard_validation.mat'),review_guard_exports();end
if isfile('guard_mc_summary.csv'),guard_mc_exports();end
end
