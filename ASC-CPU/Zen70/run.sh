#!/bin/bash
set -eo pipefail
umask 077
D=$PWD
root=/data/fyc/asc/cpu.rqF4ka
trap 's=$?; date -Is; echo "结束 $s"; echo "$s" >status' EXIT
exec 9>"$root/.compare.lock"
flock -n 9 || exit 8
test "$(hostname)" = lpy-server
test "$(id -un)" = fyc
echo '56c865cb85c7a1405120fac88740cf1edd5a989e3c06cffc07ccf65c44fb15be  zen.tar.gz' | sha256sum -c -
tar xzf zen.tar.gz
Z="$D/amd-zen-hpl-2024_10_08"
mkdir tmp
export TMPDIR="$D/tmp" LD_LIBRARY_PATH="$Z${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
date -Is; hostname; uptime; free -h; df -h /data
mpirun --version | head -2
sha256sum "$Z/xhpl" HPL.dat
ldd "$Z/xhpl" | grep -E 'libmpi|libnuma|not found'
cat -n HPL.dat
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
    jobs=sum(1 for p in subprocess.check_output(['ps','-eo','comm='],text=True).splitlines() if p.strip().startswith(('xhpl','xhpcg')))
    print('CPU空闲 %.2f%% 可用 %.2f GiB 其他HPL/HPCG %d'%(idle,mem,jobs),flush=True)
    ok=ok and idle>=95 and mem>=65 and jobs==0
exit(0 if ok else 3)
PY
}

run_zen() (
  n=$1; nt=$2; folder=$3; mode=$4
  mkdir "$folder"
  cd "$folder"
  sed "6c$n" ../HPL.dat >HPL.dat
  export OMP_NUM_THREADS=$nt BLIS_NUM_THREADS=$nt OMP_PROC_BIND=close OMP_PLACES=cores OMP_DYNAMIC=false
  opts=(--map-by "socket:PE=$nt" --bind-to core)
  if [ "$mode" = fixed ]; then
    export OMP_PLACES="{0}:16:1"
    opts=(--bind-to none)
  fi
  echo "开始 $folder N=$n 线程=$nt 模式=$mode"
  date -Is
  start=$SECONDS
  nice -n 10 timeout 1000 mpirun -np 1 "${opts[@]}" --report-bindings "$Z/xhpl" -f HPL.dat </dev/null >output.log 2>&1 || { tail -30 output.log; exit 5; }
  echo "全程秒数 $((SECONDS-start))"
  grep -Ei 'bound to|^W[RC]|PASSED|FAILED|T/V +SWP|[0-9]+ tests completed|[0-9]+ tests skipped' output.log || true
  grep -q PASSED output.log && ! grep -q FAILED output.log || { tail -20 output.log; exit 6; }
  awk -v n="$n" -v f="$folder" '$1=="WRC06R8C48c" && $2==211 && $3==n && $4==384 && $5==1 && $6==1 && $8>0 {print f,$7,$8; ok=1} END{exit !ok}' output.log >> ../times || { tail -28 output.log; exit 7; }
  echo "完成 $folder"; date -Is
)
check_idle || exit 3
run_zen 3072 2 smoke socket
cat smoke/output.log
for i in 1 2 3; do
  check_idle || { echo "负载上升，停止"; exit 3; }
  run_zen 70000 16 "zen$i" socket
done
cat times
if awk '/^zen/{if($3>=869) ok=1} END{exit ok}' times; then
  check_idle || exit 3
  run_zen 70000 16 fixed fixed
fi
cat times
du -sh .
