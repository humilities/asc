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
Z="$root/results/zen70.qpwX0t/amd-zen-hpl-2024_10_08"
cp "$root/results/zen70.qpwX0t/HPL.dat" .
echo "cd460c5392f15e1b56f245a1763e312e6c61ff55c7542ddb9d7b19560dd81491  $Z/xhpl" | sha256sum -c -
echo "e88b574d3823c26cf4c999416833adc4f36179897b0a1bc67c67514bf59c519d  HPL.dat" | sha256sum -c -
mkdir tmp
export TMPDIR="$D/tmp" LD_LIBRARY_PATH="$Z${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
date -Is; hostname; uptime; free -h; df -h /data
mpirun --version | head -2
sha256sum "$Z/xhpl" HPL.dat
ldd "$Z/xhpl" | grep -E 'libmpi|libnuma|not found'
cat -n HPL.dat
check_idle(){

  python3 - "$1" <<'PY'
import os,time,subprocess,sys
need=8*int(sys.argv[1])**2/2**30+30
print('可用内存下限 %.2f GiB'%need,flush=True)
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
    ok=ok and idle>=95 and mem>=need and jobs==0
exit(0 if ok else 3)
PY
}

run_nb() (
  m=$1; d=$2; folder=$3
  mkdir "$folder" || exit 8
  cd "$folder" || exit 8
  sed -e "17c$m" -e "19c$d" ../HPL.dat >HPL.dat
  cmp <(sed '17d;19d' HPL.dat) <(sed '17d;19d' ../HPL.dat) || exit 8
  export OMP_NUM_THREADS=16 BLIS_NUM_THREADS=16 OMP_PROC_BIND=close OMP_PLACES="{0}:16:1" OMP_DYNAMIC=false
  echo "开始 $folder N=70000 NB=384 NBMIN=$m NDIV=$d"
  date -Is
  start=$SECONDS
  nice -n 10 timeout 1000 mpirun -np 1 --bind-to none --report-bindings "$Z/xhpl" -f HPL.dat </dev/null >output.log 2>&1 || { tail -25 output.log; exit 5; }
  echo "全程秒数 $((SECONDS-start))"
  grep -Ei '^W[RC][CR0-9]|^NBMIN|^NDIV|PASSED|FAILED|T/V +SWP|[0-9]+ tests completed|[0-9]+ tests skipped' output.log || true
  grep -q PASSED output.log && ! grep -q FAILED output.log || { tail -20 output.log; exit 6; }
  awk -v m="$m" -v d="$d" -v f="$folder" '$1=="NBMIN"{a=$NF} $1=="NDIV"{b=$NF} /^WRC06R/ && $2==211 && $3==70000 && $4==384 && $5==1 && $6==1 && $8>0 && a==m && b==d {print f,$7,$8,m,d; ok=1} END{exit !ok}' output.log >> ../times || exit 7
  echo "完成 $folder"; date -Is
)
for pair in 48:8 24:4 96:2 32:6 64:8 16:4 48:2 24:6 96:8 32:4 64:2 16:6 48:4 24:8 96:6 32:2 64:4 16:8 48:6 24:2 96:4 32:8 64:6 16:2; do
  m=${pair%:*}; d=${pair#*:}
  echo "检查 $pair"; date -Is
  check_idle 70000 || exit 3
  run_nb "$m" "$d" "M${m}D$d"
done
read -r m d < <(awk '$3+0>v {m=$4;d=$5;v=$3+0} END{print m,d}' times)
for i in 2 3; do
  echo "复查 $m:$d"; date -Is
  check_idle 70000 || exit 3
  run_nb "$m" "$d" "M${m}D${d}_$i"
done
cat times
free -h
du -sh .
