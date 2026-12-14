#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 5 || $# -gt 9 ]]; then
  cat >&2 <<EOF
Usage:
  HPL_BIN=/abs/xhpl OUT_ROOT=/abs/results [THREADS=1] [LAUNCHER=mpirun] [MPIRUN_EXTRA_ARGS="..."] \\
    $0 RANKS P Q N NB [PFACT] [RFACT] [BCAST] [DEPTH]

Defaults for optional HPL.dat tuning parameters:
  PFACT=2 (Right), RFACT=2 (Right), BCAST=1 (1ringM), DEPTH=1
EOF
  exit 2
fi

ranks=$1; p=$2; q=$3; n=$4; nb=$5
pfact=${6:-2}
rfact=${7:-2}
bcast=${8:-1}
depth=${9:-1}

for value in "$ranks" "$p" "$q" "$n" "$nb"; do
  [[ "$value" =~ ^[1-9][0-9]*$ ]] || { echo 'RANKS, P, Q, N, NB must be positive integers' >&2; exit 2; }
done
for value in "$pfact" "$rfact" "$bcast" "$depth"; do
  [[ "$value" =~ ^[0-9]+$ ]] || { echo 'PFACT, RFACT, BCAST, DEPTH must be non-negative integers' >&2; exit 2; }
done
(( p * q == ranks )) || { echo 'P * Q must equal RANKS' >&2; exit 2; }

[[ -x "${HPL_BIN:-}" ]] || { echo 'Set HPL_BIN to an executable xhpl' >&2; exit 2; }
[[ "$HPL_BIN" = /* ]] || { echo 'HPL_BIN must be an absolute Linux path' >&2; exit 2; }

launcher=${LAUNCHER:-mpirun}
case "$launcher" in
  mpirun|srun) command -v "$launcher" >/dev/null || { echo "Missing launcher: $launcher" >&2; exit 2; } ;;
  *) echo 'LAUNCHER must be mpirun or srun' >&2; exit 2 ;;
esac

out_root=${OUT_ROOT:-$PWD/week2-results/hpl}
mkdir -p "$out_root"
out_root=$(cd "$out_root" && pwd -P)
run_dir=$(mktemp -d "$out_root/HPL_$(date +%Y%m%d_%H%M%S)_XXXXXX")

threads=${THREADS:-1}
[[ "$threads" =~ ^[1-9][0-9]*$ ]] || { echo 'THREADS must be positive' >&2; exit 2; }
export OMP_NUM_THREADS=$threads OPENBLAS_NUM_THREADS=$threads BLIS_NUM_THREADS=$threads MKL_NUM_THREADS=$threads

cat >"$run_dir/HPL.dat" <<EOF
HPLinpack benchmark input file
Output in HPL.out
HPL.out
6
1
$n
1
$nb
0
1
$p
$q
16.0
1
$pfact
1
4
1
2
1
$rfact
1
$bcast
1
$depth
1
64
0
0
1
8
EOF

if ! awk 'NR==10 {grids=$1} NR==11 {p=$1} NR==12 {q=$1} NR==18 {nrec=$1} NR==19 {ndiv=$1} END {exit !(NR==31 && grids==1 && p>0 && q>0 && nrec==1 && ndiv>=2)}' "$run_dir/HPL.dat"; then
  echo 'Generated HPL.dat failed 31-line structure check:' >&2
  nl -ba "$run_dir/HPL.dat" >&2
  exit 2
fi

extra_args_str=${MPIRUN_EXTRA_ARGS:-}
{
  printf 'RANKS=%s P=%s Q=%s N=%s NB=%s PFACT=%s RFACT=%s BCAST=%s DEPTH=%s THREADS=%s LAUNCHER=%s\n' \
    "$ranks" "$p" "$q" "$n" "$nb" "$pfact" "$rfact" "$bcast" "$depth" "$threads" "$launcher"
  printf 'MPIRUN_EXTRA_ARGS=%s\n' "$extra_args_str"
  printf 'HPL_BIN=%s\n' "$HPL_BIN"
  command -v sha256sum >/dev/null && printf 'HPL_BIN_SHA256=%s\n' "$(sha256sum "$HPL_BIN" | awk '{print $1}')"
} >"$run_dir/parameters.txt"

{
  printf '=== BEFORE RUN ===\n'
  free -h || true
  command -v nvidia-smi >/dev/null && nvidia-smi --query-gpu=index,memory.used,temperature.gpu,power.draw --format=csv || true
} >"$run_dir/sys_monitor.log" 2>&1

printf 'Run directory: %s\n' "$run_dir"
cd "$run_dir"
start=$(date +%s)

read -r -a extra_args <<< "$extra_args_str"

set +e
if [[ "$launcher" == srun ]]; then
  srun --ntasks="$ranks" "${extra_args[@]}" "$HPL_BIN" >stdout.log 2>stderr.log
else
  mpirun -np "$ranks" "${extra_args[@]}" "$HPL_BIN" >stdout.log 2>stderr.log
fi
status=$?
set -e

elapsed=$(( $(date +%s) - start ))
printf 'exit_code=%s\nelapsed_wall_s=%s\n' "$status" "$elapsed" >>parameters.txt

{
  printf '\n=== AFTER RUN ===\n'
  free -h || true
  command -v nvidia-smi >/dev/null && nvidia-smi --query-gpu=index,memory.used,temperature.gpu,power.draw --format=csv || true
} >>"$run_dir/sys_monitor.log" 2>&1

echo "Exit: $status | Wall: ${elapsed}s | Dir: $run_dir"
grep -E '^(WR|WC)[0-9A-Z]+|PASSED|FAILED' stdout.log HPL.out 2>/dev/null || true
exit "$status"
