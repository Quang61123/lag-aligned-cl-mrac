#!/bin/bash
# per run: timeouts before / after controller start, dWrms, dWrms5
cd ${RUN_DIR:-/root/sitl}/runs
echo run,to_pre,to_post,dWrms,dWrms5
for d in */; do d=${d%/}; f=$d/px4.log; [ -f $f ] || continue
 pre=$(awk '/cl_mrac: start/{s=1} /TIMEOUT/{if(s) a++; else b++} END{print b+0","a+0}' $f)
 dwa=$(grep -h '^dWrms,' $d/log.csv.summary 2>/dev/null | cut -d, -f2)
 dw=$(grep -h '^dWrms5,' $d/log.csv.summary 2>/dev/null | cut -d, -f2)
 echo $d,$pre,$dwa,$dw
done
