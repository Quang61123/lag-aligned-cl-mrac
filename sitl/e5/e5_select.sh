#!/bin/bash
# E5 gain selection: hover 25 s at 2 m, seeds 7101-7105, LQR and CL-Both gamma_o in {160,320,640}.
cd ${RUN_DIR:-/root/sitl}; export SPEED=1 SETTLE=30
for seed in 7101 7102 7103 7104 7105; do
  SEED=$seed ./run_case_g.sh e5h_c0_${seed} 0 3 0 25
  for g in 160 320 640; do SEED=$seed GAIN=$g ./run_case_g.sh e5h_g${g}_${seed} 1 3 0 25; done
done
echo E5_SELECT_DONE
