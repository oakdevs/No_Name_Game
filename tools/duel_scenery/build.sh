#!/bin/bash
# Builds the named props (all if none are named), each in its own process. Example: build.sh green:oak stone:tower
# PY: Blender as a Python module.
cd "$(dirname "$0")"; PY=${PY:-python3}; LOG=${LOG:-/tmp}
export OMP_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2
if [ $# = 0 ]; then for f in green stone dry frost; do for n in $(sed -n 's/^    *//;/^ALL = /,/}/p' $f.py | grep -o '"[a-z_]*":' | tr -d '":'); do set -- "$@" $f:$n; done; done; fi
for j in "$@"; do nice -n 10 "$PY" "${j%%:*}.py" "${j#*:}" > "$LOG/build_${j#*:}.log" 2>&1 & done; wait
for j in "$@"; do grep -hE "^PROP|Error" "$LOG/build_${j#*:}.log" || echo "$j: no result"; done
