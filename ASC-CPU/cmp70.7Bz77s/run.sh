#!/bin/bash
set -eo pipefail
umask 077
root=/data/fyc/asc/cpu.rqF4ka
cd "$root"
batch=$(dirname "$(realpath "$0")")
trap 's=$?; echo "$s" > "$batch/status"; date -Is; echo "结束 $s"' EXIT
exec 9>"$root/.compare.lock"
flock -n 9 || exit 8
test "$(hostname)" = lpy-server
test "$(id -un)" = fyc
date -Is; hostname; uptime; free -h; df -h /data
mpirun --version | head -2
sha256sum bin/xhpl amd5.53lx4y/hpl-2.3/bin/AMD5/xhpl
check_idle(){
  python3 - <<'PY'
import os,time,subprocess
def snap():
    a=list(map(int,open('/proc/stat').readline().split()[1:9]))
    return sum(a),a[3]
ok=set(range(16))<=os.sched_getaffinity(0)
last=snap()
for i in range(3):
    time.sleep(4)
    v=snap()
    idle=100*(v[1]-last[1])/max(1,v[0]-last[0])
    last=v
    mem=next(int(x.split()[1])/1048576 for x in open('/proc/meminfo') if x.startswith('MemAvailable:'))
    jobs=sum(1 for p in subprocess.check_output(['ps','-eo','comm='],text=True).splitlines() if p.strip() in ('xhpl','xhpcg'))
    print('CPU空闲 %.2f%% 可用 %.2f GiB 其他HPL/HPCG %d'%(idle,mem,jobs),flush=True)
    ok=ok and idle>=95 and mem>=65 and jobs==0
exit(0 if ok else 3)
PY
}
run_one() (
  label=$1
  if [[ $label == AOCL ]]; then
    source ./amd5.53lx4y/env-amd.sh
    ldd "$HPL_BIN" | grep libblis-mt
  else
    source ./env.sh
    export OPENBLAS_VERBOSE=2
  fi
  export TMPDIR="$root/tmp" THREADS=16 MPIRUN_EXTRA_ARGS="--bind-to none" OUT_ROOT="$batch/$label-$2"
  echo "开始 $label $2"; date -Is
  nice -n 10 taskset -c 0-15 bash run_hpl_tune.sh 1 1 1 70000 384 </dev/null || { tail "$OUT_ROOT"/HPL_*/stderr.log; exit 5; }
  d=$(ls -d "$OUT_ROOT"/HPL_*)
  cat "$d/parameters.txt"
  head -5 "$d/stderr.log"
  cmp "$d/HPL.dat" "$root/amd5.53lx4y/HPL.dat.70000"
  sha256sum "$d/HPL.dat"
  grep -q PASSED "$d/stdout.log" || exit 6
  if grep -q FAILED "$d/stdout.log"; then exit 7; fi
  awk -v l="$label" -v n="$2" -v d="$d" '/^W[RC]/{print l,n,$2,$3,$4,$5,$6,$7,d}' "$d/stdout.log" >> "$batch/measurements.txt"
  echo "完成 $label $2"; date -Is
)
i=0
for lib in OpenBLAS AOCL AOCL OpenBLAS OpenBLAS AOCL; do
  i=$((i+1))
  echo "检查 $i"; date -Is
  if ! check_idle; then echo "资源不足，停止"; exit 3; fi
  run_one "$lib" "$i"
done
cat "$batch/measurements.txt"
