#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
R=$PWD
export TMPDIR="$R/tmp"
mkdir -p tmp logs bin
sha256sum -c SHA256SUMS
exec > >(tee -a logs/install.log) 2>&1
trap 'echo "失败，行号 $LINENO"; tail -15 "$R/logs/build.log"' ERR
hostname; id -un; gcc --version | head -1; mpirun --version | head -2
dpkg-deb -x blas.deb blas
tar xzf hpl.tar.gz
tar xzf hpcg.tar.gz
cd hpl-2.3
sed -E "s|^ARCH +.*|ARCH = ASC|;s|^TOPdir +.*|TOPdir = $PWD|" setup/Make.Linux_PII_CBLAS > Make.ASC
cat >> Make.ASC <<EOF

MPinc =
MPlib =
CC = mpicc
LINKER = mpicc
LAinc = -I$R/blas/usr/include/x86_64-linux-gnu/openblas-pthread
LAlib = $R/blas/usr/lib/x86_64-linux-gnu/openblas-pthread/libopenblas.a -lgfortran -lpthread -lm
CCFLAGS += -march=native
EOF
echo HPL
make arch=ASC > "$R/logs/build.log" 2>&1
cd "$R/hpcg-master"
sed 's/-ffast-math -ftree-vectorize -ftree-vectorizer-verbose=0/-march=native/' setup/Make.MPI_GCC_OMP > setup/Make.ASC
echo HPCG
make -j2 arch=ASC >> "$R/logs/build.log" 2>&1
cd "$R"
ln -sf ../hpl-2.3/bin/ASC/xhpl bin/xhpl
ln -sf ../hpcg-master/bin/xhpcg bin/xhpcg
cat > env.sh <<EOF
export HPL_BIN="$R/bin/xhpl" HPCG_BIN="$R/bin/xhpcg" OUT_ROOT="$R/results"
export PATH="$R/bin:\$PATH"
EOF
source env.sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
mkdir -p smoke/{hpl,hpcg}
cd smoke/hpl
sed '5c1
6c2048
7c1
8c128
10c1
11c1
12c1
14c1
15c2
16c1
17c4
20c1
21c2' "$R/hpl-2.3/testing/ptest/HPL.dat" > HPL.dat
timeout 90 mpirun -np 1 "$HPL_BIN" > run.log 2>&1
grep PASSED run.log
cd ../hpcg
printf 'HPCG benchmark input file\nASC\n32 32 32\n5\n' > hpcg.dat
timeout 90 mpirun -np 2 "$HPCG_BIN" > run.log 2>&1
grep 'HPCG result is VALID' HPCG*.txt
echo "完成 $R"