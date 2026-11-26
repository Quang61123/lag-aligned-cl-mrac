# Selection and evaluation protocols

## Activity budget
The budget is 1.05 times the S7 command activity `DW` of LQR (seed 1). It constrains only the noisy step S7; maneuver activity is reported but not constrained.

## Seed-1 selection
For each family, the candidate with the lowest design cost J (mean RMSE5 over S2-S4) whose seed-1 S7 activity is within the budget.

## Guarded selection
Candidates: composite families with their other hyperparameters fixed and gains CL-att/CL-Outer {40, 80, 160}, CL-Inner {160, 320, 640}, CL-Both and CL-LPF {640, 1280, 2560}; comparators (GEO-DOB, INDI, INDI-RPM, INDI-2nd, L1) with their ten lowest-cost admissible seed-1 candidates. A candidate passes when max(maximum S7 activity over seeds 4001-4020, mean + 3 sample standard deviations) does not exceed the budget. The lowest-cost passing candidate is selected. The factor 3 is a conservative design choice, not a distributional guarantee. The rule text and the time it was fixed are in `artifacts/guard_rule_frozen.json`. Selected profiles are validated on seeds 5001-5100.

## Monte Carlo
Development draws: 100 recorded draw definitions (50 S2 + noise, 50 S4 + noise) with common disturbances, plant parameters and noise seeds across profiles (`artifacts/mc_draw_definitions.csv`). They were reused across analyses and are not an independent holdout.
Fresh draws (E4): seeds 9001-9100, run once with profiles fixed before the run.
Completion failures and completed runs with RMSE5 > 10 m are counted separately; error and activity summaries condition on completed runs. Paired comparisons use two-sided tests with Holm correction within each scenario and percentile bootstrap intervals (10000 resamples, fixed seeds). The practical margin of +/-1 mm for paired median differences was fixed before the computation.

## GEO-DOB refinement
Local refinement over position scales {0.5, 1, 2}, attitude scales {0.25, 0.5, 1}, DOB time constant {0.1, 0.2, 0.4} s and reference time constant {0.4, 0.6, 0.8, 1.2, 1.6} s, extended by {3.2, 6.4} s when the best value lies on the upper edge. Selection uses S2-S4 and seed-1 S7 only.

## Grid refinement of the comparators
When the selected INDI or L1 candidate lies on a grid edge, the grid is extended along that dimension (`agent_stage_refine.m`, `agent_refine_round1.m`).
