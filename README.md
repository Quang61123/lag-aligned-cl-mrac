# Lag-aligned composite-learning MRAC for quadrotors

MATLAB/Simulink and PX4 SITL code for a radial-basis-function neural model reference adaptive controller (MRAC) of a quaternion quadrotor cascade with composite learning. The composite prediction error uses the input the vehicle actually realizes: the commanded thrust and torques are passed through a nominal first-order motor model and combined with the measured attitude, so no acceleration or rotor-speed measurement is needed.

All controllers are tuned and compared under a common limit on noise-driven rotor-command activity (`DW`, the RMS sample-to-sample change of the rotor-speed commands in the noisy step scenario S7).

## Controllers

| Name in tables | ID in code and data | Description |
|---|---|---|
| LQR | `LQR` | Quaternion cascade LQR, no adaptation |
| MRAC | `MRAC` | Conventional MRAC with a linear regressor |
| B1 | `B1` | Surrogate of a published FFNN-MRAC/RNN design (Madebo et al. 2024), re-implemented here |
| NN-MRAC | `NN-MRAC` | RBF-NN MRAC without composite term |
| CL-ucmd | `CL-ucmd` | Composite learning with the commanded (tilt-limited) acceleration in the target |
| CL-att | `CL-att`, `PRED-none` | Composite learning, measured attitude, commanded thrust/torque |
| CL-Outer, CL-Inner | `PRED-outer`, `PRED-inner` | Motor model in the outer or inner target only |
| CL-Both | `PROPOSED`, `PRED-both` | Motor model in both targets (lag-aligned targets) |
| CL-LPF | `motmod = 2` | First-order low-pass filter with the motor time constant instead of the motor model |
| GEO-DOB | `GEO-DOB` | Geometric tracking control with a disturbance observer |
| INDI, INDI-RPM, INDI-2nd | `INDI` (+ `indi_rpm`, `indi_ord`) | Incremental nonlinear dynamic inversion on the LQR cascade |
| L1 | `L1` | Piecewise-constant L1-type augmentation of the LQR cascade |

`G` after a name denotes the multi-seed guarded gain selection (`GUARD-*` in data files). The IDs are kept as they appear in the archived data so that every file can be matched to the scripts that read it.

## Repository layout

```
matlab/                 simulation model, controllers, tuning and evaluation pipeline
  artifacts/            compact inputs: selected gains, draw definitions, grids (see below)
  agent/                extended comparators (INDI, L1, GEO-DOB studies), mechanism and Monte Carlo studies
    overrides_studies/  controller files used by the E1-E4 studies (CL-LPF, INDI-RPM)
    overrides_variants/ measurement-path variant and second-order INDI (B2, B4)
  studies/              drivers that run the study stages and the follow-up analyses
  docs/                 selection and Monte Carlo protocols, checksum lists
  control_system.slx    Simulink model sharing the MATLAB plant and controller functions
results/                archived outputs (CSV, JSON, small MAT) of every study stage
sitl/                   C++ port of the controller, PX4 v1.15.4 patch and SITL scripts
```

## Requirements

* MATLAB R2026b with Simulink, Control System Toolbox, Deep Learning Toolbox, Statistics and Machine Learning Toolbox, Signal Processing Toolbox, Optimization Toolbox and Parallel Computing Toolbox. MATLAB Coder is optional (MEX timing only).
* Python 3 with numpy, pandas, scipy and matplotlib for the analysis scripts in `matlab/agent` and `matlab/studies`.
* For SITL: Linux or WSL2, PX4-Autopilot v1.15.4 build dependencies.

## Quick check

Open MATLAB in `matlab/`:

```matlab
check_package                      % SHA-256 of the numerical kernels and of artifacts/
out = run_example('guard-both');   % 8 s prefix of scenario S6 with the guarded CL-Both gains
out = run_example('guard-inner');
out = run_example('seed1-both');
```

The examples use frozen gains and write to `matlab/runs/` (ignored by Git).

## Full reproduction

```matlab
run_all   % source-only pipeline: design, B1 training, tuning, scenarios, Monte Carlo, sensitivities, Simulink, exports
```

`run_all` creates `runs/submission_validation_<timestamp>/`, copies the sources (no trained networks, gains or results) and runs 26 stages. It takes many hours. A failed stage can be resumed with the copy of `resume_validation.m` in that folder.

Studies that start from the archived gains in `artifacts/`:

| Entry point | Content |
|---|---|
| `run_guard_montecarlo`, `run_review_improvements` | Guarded gain selection and its paired Monte Carlo |
| `studies/stageB1_driver(root)`, `studies/stageB2_driver` | INDI and L1 grids, refinement, evaluation, excitation and local linearization |
| `studies/stageD1_driver(root, NW)` ... `stageD3_driver` | E1 target-filtering mechanism, E2 activity spectra and two-dimensional budgets, E3 uniform guard for the comparators, E4 fresh Monte Carlo, E6/E7 additions |
| `studies/r2_driver(root, NW)` | Mis-specified motor constant, 40-seed guard, L1 near the budget |
| `agent/overrides_variants/r5_go` | Measurement-path variant (gyro vibration, gyro filter, delay) and INDI-2nd |
| `studies/indi2_rbf_driver(root, NW)`, `studies/indi2_rbf_analyze.py` | INDI-2nd cut-off grid extended to 128 Hz; composite laws with the RBF entries of the regressors removed |

`root` is the repository root and `NW` the number of MATLAB workers. `queue_run.m` starts `NW` separate `matlab -batch` workers on Windows; `parfor_run.m` is the Parallel Computing Toolbox alternative. Each job has its own seed, so both give the same results. The Python scripts take the `results/` folder (or a stage output folder) as their first argument; see the docstring at the top of each script.

The regression checks `agent_regression` and `agent_r4_regression` re-run archived profiles and compare them with the archived benchmark files.

## Data

`matlab/artifacts/` holds the inputs that the examples and the fixed-input studies read: selected controllers (`gains.mat`, `guard_selected_controllers.mat`, `extended_controllers.mat`, ...), Monte Carlo draw definitions, tuning grids and the comparator grids in `artifacts/agent/`. `docs/artifact_sha256.csv` lists their checksums.

`results/` holds the outputs of each stage:

| Folder | Stage |
|---|---|
| `pipeline/` | `run_all` pipeline (deterministic scenarios, Monte Carlo, sensitivities, guarded selection) |
| `comparators/` | INDI and L1 grids, evaluation, excitation and linearization |
| `studies/` | E1-E4 and the E6/E7 additions |
| `followup_a/` | Motor-constant mismatch, 40-seed guard, L1 near the budget, one-axis linear model |
| `followup_b/` | Measurement-path variant and INDI-2nd |
| `indi2_rbf/` | INDI-2nd cut-off extension and composite laws without RBF neurons (plan in `PLAN.md`) |
| `sitl/` | PX4 SITL summaries, gain selection and port check |

Raw trajectories are not stored; the pipeline regenerates them.

## Assumptions and limits

The plant parameters and every value marked `% ASSUMED` are documented in `matlab/design_specs.m`. The results are simulation results. The activity guard (maximum over 20 seeds and mean plus three standard deviations within the budget) is an empirical rule, not a probabilistic guarantee. B1 is a re-implementation inspired by the published design, not a reproduction of it. The PX4 SITL check uses the SIH simulator; see `sitl/README.md` for its plant differences and host-related sensor timeouts.

## Citation and license

See `CITATION.cff` for the citation. The code and the archived result files in this repository are released under the MIT License (`LICENSE`). The patch `sitl/px4_patch/px4_v1.15.4_clmrac.diff` modifies files of the PX4 Autopilot; those modified PX4 files remain under the PX4 license (BSD-3-Clause).
