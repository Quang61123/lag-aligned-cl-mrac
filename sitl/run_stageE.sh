#!/bin/bash
# Stage E: SITL campaign, then E5 gain selection; validation is NOT started here.
cd ${RUN_DIR:-/root/sitl}
echo "CAMPAIGN START $(date)"
./campaign.sh > campaign.log 2>&1
echo "CAMPAIGN END $(date)"
echo "E5 SELECT START $(date)"
./e5_select.sh > e5_select.log 2>&1
echo "E5 SELECT END $(date)"
mkdir -p ${RUN_DIR:-/root/sitl}/e5_out
python3 e5_analyze.py ${RUN_DIR:-/root/sitl}/runs ${RUN_DIR:-/root/sitl}/e5_out > ${RUN_DIR:-/root/sitl}/e5_out/e5_analyze_select.txt 2>&1
cat ${RUN_DIR:-/root/sitl}/e5_out/e5_analyze_select.txt
echo "STAGE E SELECT DONE $(date)"
