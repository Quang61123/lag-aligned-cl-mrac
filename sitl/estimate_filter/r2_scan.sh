#!/bin/bash
cd ${RUN_DIR:-/root/sitl}/runs_r2
echo run,to_pre,to_post,RMSE5_m,dWrms,dWrms5
for d in */; do d=${d%/}; f=$d/px4.log; [ -f $f ] || continue
 pre=$(awk '/cl_mrac: start/{s=1} /TIMEOUT/{if(s) a++; else b++} END{print b+0","a+0}' $f)
 g() { grep -h "^$1," $d/log.csv.summary 2>/dev/null | cut -d, -f2; }
 echo $d,$pre,$(g RMSE5_m),$(g dWrms),$(g dWrms5)
done
