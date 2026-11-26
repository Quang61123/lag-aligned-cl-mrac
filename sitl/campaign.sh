#!/bin/bash
# SITL campaign. Seeds 7001-7005 (not used by the MATLAB studies).
cd ${RUN_DIR:-/root/sitl}
export SPEED=1 SETTLE=30
for seed in 7001 7002 7003 7004 7005; do
  for c in 0 1; do
    SEED=$seed ./run_case.sh s2_c${c}_${seed} $c 2 0 60
    SEED=$seed ./run_case.sh wind_c${c}_${seed} $c 2 1 60
    SEED=$seed ./run_case.sh hover_c${c}_${seed} $c 3 0 25
  done
done
for c in 0 1; do
  SEED=7001 ./run_case.sh gts2_c${c} $c 2 0 60 gt
  SEED=7001 ./run_case.sh gtwind_c${c} $c 2 1 60 gt
done
echo CAMPAIGN_DONE
