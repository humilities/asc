#!/usr/bin/env bash
set -euo pipefail
umask 077
cd /data/fyc/asc/cpu.rqF4ka
source ./env.sh
export TMPDIR="$PWD/tmp" OPENBLAS_VERBOSE=2 THREADS=16 MPIRUN_EXTRA_ARGS="--bind-to none"
mkdir -p results
export OUT_ROOT=$(mktemp -d "$PWD/results/base_XXXXXX")
exec > >(tee "$OUT_ROOT/baseline.log") 2>&1
echo "$OUT_ROOT"
hostname; date -Is; uptime; free -h
taskset -pc $$
lscpu -p=CPU,CORE | grep -v '^#' | head -16
if ! awk '/MemAvailable/ {exit ($2<12582912)}' /proc/meminfo; then echo '可用内存不足'; exit 3; fi
if ! awk '$1>8 {exit 1}' /proc/loadavg; then echo '负载过高'; exit 4; fi
for i in 1 2 3; do
  echo "第 $i 次"; date -Is
  taskset -c 0-15 bash run_hpl_tune.sh 1 1 1 24576 384 </dev/null &
  job=$!
  sleep 3
  ps -C xhpl -u "$USER" -o comm,pid,nlwp,pcpu,rss --no-headers | awk '$1=="xhpl"' || :
  wait "$job" || { tail "$OUT_ROOT"/HPL_*/stderr.log; exit 5; }
  d=$(ls -dt "$OUT_ROOT"/HPL_* | head -1)
  head -6 "$d/stderr.log"
  grep -q PASSED "$d/stdout.log" && ! grep -q FAILED "$d/stdout.log" || exit 6
  if [ "$i" = 1 ]; then cat "$d/parameters.txt"; cat "$d/stdout.log"; fi
done
date -Is
