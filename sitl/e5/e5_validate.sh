#!/bin/bash
# E5 validation: selected CL-Both gain G and LQR; S2, S2+wind, hover; seeds 7201-7205.
# usage: e5_validate.sh <gain>
cd ${RUN_DIR:-/root/sitl}; export SPEED=1 SETTLE=30; G=$1
for seed in 7201 7202 7203 7204 7205; do
  SEED=$seed ./run_case_g.sh e5v_s2_c0_${seed} 0 2 0 60
  SEED=$seed GAIN=$G ./run_case_g.sh e5v_s2_g${G}_${seed} 1 2 0 60
  SEED=$seed ./run_case_g.sh e5v_wind_c0_${seed} 0 2 1 60
  SEED=$seed GAIN=$G ./run_case_g.sh e5v_wind_g${G}_${seed} 1 2 1 60
  SEED=$seed ./run_case_g.sh e5v_hover_c0_${seed} 0 3 0 25
  SEED=$seed GAIN=$G ./run_case_g.sh e5v_hover_g${G}_${seed} 1 3 0 25
done
echo E5_VALIDATE_DONE
