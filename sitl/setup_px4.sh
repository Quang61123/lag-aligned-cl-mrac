#!/bin/bash
# Build PX4 v1.15.4 SITL (SIH) with the local patch and the cl_mrac module, then copy the run scripts.
# Environment: PX4_DIR (default /root/px4), RUN_DIR (default /root/sitl), SITL_DIR (default: this folder).
set -eo pipefail
S=${SITL_DIR:-$(cd "$(dirname "$0")" && pwd)}
PX4=${PX4_DIR:-/root/px4}; RUN=${RUN_DIR:-/root/sitl}
echo "START $(date)"
if [ ! -d "$PX4/.git" ]; then
  git clone --branch v1.15.4 --recurse-submodules https://github.com/PX4/PX4-Autopilot.git "$PX4"
fi
cd "$PX4"
git checkout -f v1.15.4
git submodule sync --recursive
git submodule update --init --recursive --jobs 8
echo "HEAD $(git rev-parse HEAD)"
git apply --reverse --check "$S/px4_patch/px4_v1.15.4_clmrac.diff" 2>/dev/null && echo "patch already applied" || git apply "$S/px4_patch/px4_v1.15.4_clmrac.diff"
rm -rf src/modules/cl_mrac; cp -r "$S/px4_patch/cl_mrac" src/modules/
cp "$S/px4_patch/10045_sihsim_clmrac" ROMFS/px4fmu_common/init.d-posix/airframes/
sed -i 's/\r$//' ROMFS/px4fmu_common/init.d-posix/airframes/10045_sihsim_clmrac src/modules/cl_mrac/*
grep -n 'm0 =' src/modules/cl_mrac/ClMrac.cpp; grep -n SIH_MASS ROMFS/px4fmu_common/init.d-posix/airframes/10045_sihsim_clmrac
pip3 install --user empy==3.3.4 kconfiglib pyros-genmsg future pyulog jinja2 pyyaml jsonschema packaging toml numpy pandas matplotlib
make px4_sitl_default 2>&1 | tail -40
ls -la build/px4_sitl_default/bin/px4
mkdir -p "$RUN"
cp "$S"/run_case.sh "$S"/run_case_g.sh "$S"/campaign.sh "$S"/run_stageE.sh "$S"/analyze.py "$S"/aggregate.py "$S"/e5/*.sh "$S"/e5/*.py "$RUN"/
sed -i 's/\r$//' "$RUN"/*.sh "$RUN"/*.py; chmod +x "$RUN"/*.sh
echo "SETUP DONE $(date)"
