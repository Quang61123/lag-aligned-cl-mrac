# PX4 SITL check

PX4 v1.15.4 software-in-the-loop runs of the archived **LQR** and **guarded CL-Both (gain 1280)** controllers with PX4's built-in SIH rigid-body simulator (`sihsim`), EKF2 and the standard SIH sensor models in the loop.

## Contents
| Path | Content |
|---|---|
| `core/cl_mrac_core.hpp` | Header-only C++ port of `ctrl_step.m` (controller types 1 and 2), double precision |
| `core/port_check.cpp` | Replays MATLAB step sequences through the port and compares rotor commands |
| `matlab/export_port_reference.m` | Writes the MATLAB reference sequences in `port_check/` from the archived gains |
| `port_check/`, `port_check_result.txt` | Reference sequences and port-check output (maximum rotor-command difference) |
| `px4_patch/cl_mrac/` | PX4 module `cl_mrac` that runs the port on every 1 kHz gyro sample |
| `px4_patch/10045_sihsim_clmrac` | SIH airframe with the plant parameters of `design_specs.m`, 1 kHz loop, failsafes off |
| `px4_patch/px4_v1.15.4_clmrac.diff` | Other PX4 changes: SIH wind profile and seed, barometer-simulation seed, board configuration, airframe registration, git-header fix |
| `setup_px4.sh` | Clones and patches PX4, builds `px4_sitl_default`, copies the run scripts |
| `run_case.sh`, `run_case_g.sh`, `campaign.sh` | One run, one run with a gain option, the campaign (real-time lockstep, 30 s estimator settling) |
| `e5/` | Gain selection in SITL (`e5_select.sh`, seeds 7101-7105), validation (`e5_validate.sh`, seeds 7201-7205), analysis, and the `-G` gain option as a diff |
| `estimate_filter/` | Variant of the module with a first-order filter on the estimates seen by the adaptive part (`-E <ms>`), its run scripts (seeds 7301-7310) and timeout scan |
| `host_settings/` | Smoke tests of host settings against the simulated sensor timeouts (seeds 7401-7405) |
| `analyze.py`, `aggregate.py` | Per-run metrics; campaign summary CSV, LaTeX table and figure |

## Build and run
```
./setup_px4.sh                      # PX4_DIR (default /root/px4), RUN_DIR (default /root/sitl)
cd $RUN_DIR && ./campaign.sh && python3 aggregate.py
```
`./portcheck.sh` compiles `core/port_check.cpp` and compares the port with the MATLAB reference sequences.

## What the module does
* Inputs: `vehicle_local_position` and `vehicle_attitude` (EKF2), `vehicle_angular_velocity` (filtered gyro). Option `-g` uses the SIH ground-truth topics instead (diagnostic runs).
* NED/FRD are mapped to the z-up world and body convention of the MATLAB model with S = diag(1, -1, -1).
* Output: `actuator_motors` (u_i = Omega_i^2 / Omega_max^2). `control_allocator` is stopped, so the PX4 position, attitude, rate and allocation stack is bypassed and the controller's own allocation (X layout) is used.
* Reference: S2 photography path (`-s 2`) or 2 m hover (`-s 3`), offset by the estimated position at start.
* Log: 100 Hz CSV; summary with RMSE5 against ground truth, TV, dWrms (all steps, and t > 5 s) and wall-clock step-time statistics (std::chrono around the controller step only).

## Plant differences with respect to the MATLAB model
X rotor layout with the same arm length (roll and pitch arms l/sqrt(2)); SIH explicit Euler integration at 1 kHz; first-order lag on normalized thrust (20 ms) instead of rotor speed; output quantized to 1/1000 by the simulated PWM driver; SIH sensor models and EKF2 instead of additive Gaussian noise; estimates published at the EKF rate (zero-order hold in the 1 kHz loop). Gains are not retuned.

## Seeds and timing
Campaign seeds 7001-7005 (`PX4_SIH_SEED`; the barometer simulation uses seed + 1). All simulated sensors share the C `rand()` stream across threads, so runs with the same seed are not bit-identical. Run in real time (`SPEED=1`): under load, the simulated barometer and magnetometer report wall-clock TIMEOUT failures, which raise command activity. Avoid other heavy jobs on the host during a campaign.
