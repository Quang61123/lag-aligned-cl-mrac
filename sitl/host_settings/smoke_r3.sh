#!/bin/bash
# Host-setting smoke tests: hover LQR seeds 7401-7405, options O1..O4; stop at first clean option.
cd ${RUN_DIR:-/root/sitl}; mkdir -p runs_r3
count() { awk '/TIMEOUT/{n++} END{print n+0}' $1/px4.log; }
pf() { grep -c "Preflight Fail" $1/px4.log; }
opt() { # name settle speed nice
  local name=$1 tot=0
  for s in 7401 7402 7403 7404 7405; do
    SEED=$s SETTLE=$2 SPEED=$3 NICECMD="$4" TAUE=0 GAIN=1280 ./run_case_r3.sh smoke_${name}_$s 0 3 0 25 > /dev/null
    d=runs_r3/smoke_${name}_$s; n=$(count $d); p=$(pf $d); tot=$((tot+n))
    echo "$name,$s,$n,$p,$(grep -h '^RMSE5_m,\|^dWrms5,' $d/log.csv.summary 2>/dev/null | cut -d, -f2 | tr '\n' ',')"
  done
  echo "OPTION $name total_timeouts=$tot"
  [ $tot -eq 0 ]
}
echo "START $(date)"
echo "option,seed,timeouts,preflight_fail,RMSE5,dWrms5"
opt O1 60 1 "" && { echo "CLEAN O1"; exit 0; }
opt O2 30 1 "nice -n -20" && { echo "CLEAN O2"; exit 0; }
opt O3 30 0.5 "" && { echo "CLEAN O3"; exit 0; }
opt O4 60 0.5 "nice -n -20" && { echo "CLEAN O4"; exit 0; }
echo "NOT CLEAN $(date)"
