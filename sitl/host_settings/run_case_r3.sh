#!/bin/bash
# run_case.sh plus the estimate-filter option (TAUE in ms, default 0) and gain (GAIN).
# usage: run_case_r2.sh <name> <ctrl 0|1> <scen 2|3> <wind 0|1> <T>
set -u
B=${PX4_DIR:-/root/px4}/build/px4_sitl_default
NAME=$1; CTRL=$2; SCEN=$3; WIND=$4; T=$5
D=${RUN_DIR:-/root/sitl}/runs_r3/$NAME; rm -rf $D; mkdir -p $D; cd $D
export PX4_SIM_MODEL=sihsim_clmrac PX4_SIM_SPEED_FACTOR=${SPEED:-1} PX4_SIH_SEED=${SEED:-1234}
${NICECMD:-} $B/bin/px4 -d $B/etc > px4.log 2>&1 &
PID=$!
c() { $B/bin/px4-$1 "${@:2}" >> cmd.log 2>&1; }
for i in $(seq 1 300); do
  sleep 1
  if $B/bin/px4-listener vehicle_local_position -n 1 2>/dev/null | grep -q "xy_valid: True"; then break; fi
done
sleep ${SETTLE:-30}
c param set SIH_WIND_MODE $WIND
sleep 1
c control_allocator stop
c commander arm -f
c cl_mrac start -c $CTRL -s $SCEN -T $T -f $D/log.csv -G ${GAIN:-1280} -E ${TAUE:-0}
c cl_mrac status
for i in $(seq 1 1200); do sleep 1; [ -f $D/log.csv.summary ] && break; done
c ekf2 status
sleep 1
c shutdown; sleep 2; kill $PID 2>/dev/null; wait $PID 2>/dev/null
echo "== $NAME"; cat $D/log.csv.summary 2>/dev/null | grep -E 'RMSE5|dWrms' | tr '\n' ' '; echo
