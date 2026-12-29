#!/bin/bash
set -eo pipefail
umask 077
R=$PWD
B=$(dirname "$R")
mkdir -p logs tmp results
export TMPDIR=$R/tmp OMP_NUM_THREADS=2 BLIS_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2
exec > >(tee "$R/logs/check.log") 2>&1
trap 'echo "失败于第 $LINENO 行"; tail -15 "$R/logs/build.log" 2>/dev/null || true' ERR
hostname; date -Is; grep PRETTY_NAME /etc/os-release; mpirun --version | head -2
if [[ ! -f setenv_AOCC.sh ]]; then
  sha256sum -c checksums
  tar xf aocc-compiler-5.0.0.tar
  tar xzf aocl-blis-linux-aocc-5.0.0.tar.gz
  (cd aocc-compiler-5.0.0 && bash install.sh) >logs/install.log 2>&1
fi
cat > env-amd.sh <<EOF
source "$R/setenv_AOCC.sh"
export PATH="$R/hpl-2.3/bin/AMD5:\$PATH"
export OMPI_CC="$R/aocc-compiler-5.0.0/bin/clang"
export LD_LIBRARY_PATH="$R/amd-blis/lib/LP64:\$LD_LIBRARY_PATH"
export HPL_BIN="$R/hpl-2.3/bin/AMD5/xhpl" OUT_ROOT="$R/results" TMPDIR="$R/tmp"
EOF
source ./env-amd.sh
mpicc --showme:command
mpicc --version | head -4
mpicc --version | grep -i 'AOCC.*5\.0' >/dev/null
echo "32c5c17d22330e6f2337b681aded51637fb6008d3f0eb7c277b163fadd612830  $B/hpl.tar.gz" | sha256sum -c -
tar xzf "$B/hpl.tar.gz"
cd hpl-2.3
sed -E "s|^ARCH +.*|ARCH = AMD5|;s|^TOPdir +.*|TOPdir = $PWD|" setup/Make.Linux_PII_CBLAS >Make.AMD5
cat >>Make.AMD5 <<EOF

MPinc =
MPlib =
CC = mpicc
LINKER = mpicc
LAinc = -I$R/amd-blis/include/LP64
LAlib = -L$R/amd-blis/lib/LP64 -Wl,--start-group -lblis-mt -lomp -Wl,--end-group -lpthread -lm
CCFLAGS += -m64
EOF
make -j1 arch=AMD5 > "$R/logs/build.log" 2>&1
cd "$R"
ldd "$HPL_BIN" | tee logs/linked.txt
grep -F "libblis-mt.so" logs/linked.txt
grep -F "libomp.so" logs/linked.txt
sha256sum "$HPL_BIN" "$B/bin/xhpl" amd-blis/lib/LP64/libblis-mt.so
cp "$B/run_hpl_tune.sh" .
export THREADS=2 MPIRUN_EXTRA_ARGS="--bind-to none"
taskset -c 0,1 bash run_hpl_tune.sh 1 1 1 3072 384 </dev/null
d=$(ls -dt results/HPL_* | head -1)
grep PASSED "$d/stdout.log"
sed '6c70000' "$d/HPL.dat" > HPL.dat.70000
cat "$d/parameters.txt"
echo "验证完成 $R"
du -sh .
