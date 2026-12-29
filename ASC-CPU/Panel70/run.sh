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

for x in /sys/devices/system/cpu/cpu0/cpufreq/{cpuinfo_cur_freq,scaling_cur_freq,scaling_driver}; do echo "$x"; cat "$x" || :; done
cat >freq.py <<'PY'
import os,time,sys,statistics
from pathlib import Path
pid=int(sys.argv[1])
def read(k):
    return [float(Path('/sys/devices/system/cpu/cpu%d/cpufreq/%s'%(i,k)).read_text())/1000 for i in range(16)]
with open('cpu.csv','w') as f:
    print('epoch,source,'+','.join('cpu%d_MHz'%i for i in range(16)),file=f)
    while os.path.isdir('/proc/%d'%pid):
        for k in ['cpuinfo_cur_freq','scaling_cur_freq','cpuinfo']:
            try:
                a=read(k) if k!='cpuinfo' else [float(l.split(':')[1]) for l in open('/proc/cpuinfo') if l.startswith('cpu MHz')][:16]
                if len(a)==16 and min(a)>0:break
            except (OSError,ValueError):pass
        else:break
        print('%.3f'%time.time(),k,*a,sep=',',file=f,flush=True)
        time.sleep(2)
PY
run_pair() (
  p=$1; r=$2; folder=$3
  mkdir "$folder"; cd "$folder"
  sed -e "15c$p" -e "21c$r" ../HPL.dat >HPL.dat
  cmp <(sed '15d;21d' HPL.dat) <(sed '15d;21d' ../HPL.dat)
  export OMP_NUM_THREADS=16 BLIS_NUM_THREADS=16 OMP_PROC_BIND=close OMP_PLACES="{0}:16:1" OMP_DYNAMIC=false
  echo "开始 $folder N=70000 NB=384 PFACT=$p RFACT=$r"
  date -Is
  start=$SECONDS
  nice -n 10 timeout 1000 mpirun -np 1 --bind-to none --report-bindings "$Z/xhpl" -p -f HPL.dat </dev/null >output.log 2>&1 &
  pid=$!
  python3 ../freq.py "$pid" &
  monitor=$!
  wait "$pid" || { tail -30 output.log; exit 5; }
  echo "全程秒数 $((SECONDS-start))"
  wait "$monitor" || :
  cat output.log
  echo "采样 $folder"
  cat cpu.csv
  grep -q PASSED output.log && ! grep -q FAILED output.log || exit 6
  awk -v p="$p" -v r="$r" -v f="$folder" '/^W[RC]/ && $2==211 && $3==70000 && $4==384 && $5==1 && $6==1 && $8>0 {print f,$7,$8,p,r; ok=1} END{exit !ok}' output.log >> ../times
  echo "完成 $folder"; date -Is
)
for pair in 1:2 2:0 0:1 1:0 0:2 2:1 0:0 2:2 1:1; do
  p=${pair%:*}; r=${pair#*:}
  echo "检查 $pair"; date -Is
  check_idle 70000 || exit 3
  run_pair "$p" "$r" "P${p}R$r"
done
read -r p r < <(awk '$3+0>v {p=$4;r=$5;v=$3+0} END{print p,r}' times)
for i in 2 3; do
  echo "复查 $p:$r"; date -Is
  check_idle 70000 || exit 3
  run_pair "$p" "$r" "P${p}R${r}_$i"
done
cat times
free -h
du -sh .
