#!/bin/bash
# SITL estimate-filter follow-up. Seeds 7301-7310. Real time, 30 s settling.
cd ${RUN_DIR:-/root/sitl}
export SPEED=1 SETTLE=30 GAIN=1280
echo "START $(date)"
for seed in $(seq 7301 7310); do
  SEED=$seed TAUE=0  ./run_case_r2.sh hov_lqr_$seed 0 3 0 25
  SEED=$seed TAUE=0  ./run_case_r2.sh hov_e0_$seed  1 3 0 25
  SEED=$seed TAUE=20 ./run_case_r2.sh hov_e20_$seed 1 3 0 25
  SEED=$seed TAUE=50 ./run_case_r2.sh hov_e50_$seed 1 3 0 25
done
# rule fixed before the runs: S2 with the tau_e value of lower median hover ratio
SEL=$(python3 ${RUN_DIR:-/root/sitl}/r2_hover_select.py ${RUN_DIR:-/root/sitl}/runs_r2)
echo "S2 tau_e selected: $SEL ms"
for seed in $(seq 7301 7305); do
  SEED=$seed TAUE=0    ./run_case_r2.sh s2_lqr_$seed 0 2 0 60
  SEED=$seed TAUE=0    ./run_case_r2.sh s2_e0_$seed  1 2 0 60
  SEED=$seed TAUE=$SEL ./run_case_r2.sh s2_e${SEL}_$seed 1 2 0 60
done
echo "CAMPAIGN_R2_DONE $(date)"
