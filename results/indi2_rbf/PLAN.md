# Plan: INDI-2nd cut-off extension and composite laws without RBF neurons

Written 2026-11-25, before any of the runs below. Driver: `matlab/studies/indi2_rbf_driver.m`. Outputs: `results/indi2_rbf/`.
Rules, seeds, budgets and evaluation protocols are those of the archived studies; nothing is changed after seeing results.

## A. INDI-2nd cut-off beyond 16 Hz
* New candidates: the 16 (kappa_p, kappa_a) pairs of the INDI grid with f_c in {32, 64, 128} Hz (48 candidates), merged with the 96 archived candidates (f_c 0.5-16 Hz).
  128 Hz is the last value: at 1 kHz the semi-implicit Euler filter is still stable there, and the grid doubles as before.
* Seed-1 rule: lowest J (mean RMSE5 over S2-S4, seed 1) among candidates whose seed-1 S7 activity is within 13.0267 rad/s (1.05 x LQR).
* Guard: ten lowest-cost admissible candidates of the merged grid, S7 seeds 4001-4020; pass if max(max DW, mean + 3 SD) <= budget and all runs complete. Archived guard runs are reused for archived candidates. Lowest-J passing candidate is selected.
* If the selection differs from the archived one (k_p, k_a of INDI, 16 Hz): evaluate S1-S10 (seed 1), validation seeds 5001-5100 (S7), and the fresh draws 9001-9100 (E4, same draw definitions). Otherwise the archived evaluation stands.
* If the selection lies at 128 Hz it is reported as at the grid edge; no further extension.

## B. Composite laws without RBF neurons
* Regressors keep bias, linear terms and (inner loop) gyroscopic products; the eight RBF neurons of each loop are masked (mask_o = [1 x 7, 0 x 8], mask_i = [1 x 10, 0 x 8]).
* Families: Lin-CL-att (guarded CL-att hyperparameters: commanded thrust and torque in the targets), Lin-CL-Both (guarded CL-Both: motor model), Lin-CL-LPF (CL-LPF: first-order filter, tau_LP = 20 ms).
* Gain line gamma_o in {10, 20, ..., 5120}, gamma_i = 10 gamma_o; seed-1 rule as in A.
* Guard over the seed-1 gain and the two gains below it (seeds 4001-4020); lowest-J passing gain selected.
* Evaluation of each guarded profile as in A (S1-S10, seeds 5001-5100, fresh draws 9001-9100).
* Comparison with the archived RBF profiles (CL-att G, CL-Both G, CL-LPF G) on J, Eval6 and the fresh draws; differences are reported by size.
