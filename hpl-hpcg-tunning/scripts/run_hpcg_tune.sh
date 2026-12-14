#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 5 ]]; then
  cat >&2 <<EOF
Usage:
  HPCG_BIN=/abs/xhpcg OUT_ROOT=/abs/results [THREADS=1] [LAUNCHER=mpirun] [MPIRUN_EXTRA_ARGS="..."] \\
    $0 RANKS NX NY NZ SECONDS
EOF
  exit 2
fi

ranks=$1; nx=$2; ny=$3; nz=$4; seconds=$5
for value in "$ranks" "$nx" "$ny" "$nz" "$seconds"; do
  [[ "$value" =~ ^[1-9][0-9]*$ ]] || { echo 'All inputs must be positive integers' >&2; exit 2; }
done
(( nx >= 16 && ny >= 16 && nz >= 16 )) || { echo 'Each local dimension must be at least 16' >&2; exit 2; }

[[ -x "${HPCG_BIN:-}" ]] || { echo 'Set HPCG_BIN to an executable xhpcg' >&2; exit 2; }
[[ "$HPCG_BIN" = /* ]] || { echo 'HPCG_BIN must be an absolute Linux path' >&2; exit 2; }

launcher=${LAUNCHER:-mpirun}
case "$launcher" in
  mpirun|srun) command -v "$launcher" >/dev/null || { echo "Missing launcher: $launcher" >&2; exit 2; } ;;
  *) echo 'LAUNCHER must be mpirun or srun' >&2; exit 2 ;;
esac

out_root=${OUT_ROOT:-$PWD/week2-results/hpcg}
mkdir -p "$out_root"
out_root=$(cd "$out_root" && pwd -P)
run_dir=$(mktemp -d "$out_root/HPCG_$(date +%Y%m%d_%H%M%S)_XXXXXX")

threads=${THREADS:-1}
[[ "$threads" =~ ^[1-9][0-9]*$ ]] || { echo 'THREADS must be positive' >&2; exit 2; }
export OMP_NUM_THREADS=$threads OPENBLAS_NUM_THREADS=$threads BLIS_NUM_THREADS=$threads MKL_NUM_THREADS=$threads

cat >"$run_dir/hpcg.dat" <<EOF
HPCG benchmark input file
HPCG benchmark input file
$nx $ny $nz
$seconds
EOF

extra_args_str=${MPIRUN_EXTRA_ARGS:-}
{
  printf 'RANKS=%s NX=%s NY=%s NZ=%s SECONDS=%s THREADS=%s LAUNCHER=%s\n' \
    "$ranks" "$nx" "$ny" "$nz" "$seconds" "$threads" "$launcher"
  printf 'MPIRUN_EXTRA_ARGS=%s\n' "$extra_args_str"
  printf 'HPCG_BIN=%s\n' "$HPCG_BIN"
  command -v sha256sum >/dev/null && printf 'HPCG_BIN_SHA256=%s\n' "$(sha256sum "$HPCG_BIN" | awk '{print $1}')"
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
  srun --ntasks="$ranks" "${extra_args[@]}" "$HPCG_BIN" >stdout.log 2>stderr.log
else
  mpirun -np "$ranks" "${extra_args[@]}" "$HPCG_BIN" >stdout.log 2>stderr.log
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

report=$(find "$run_dir" -maxdepth 1 -type f -name 'HPCG-Benchmark_*.txt' | head -n 1 || true)
echo "Exit: $status | Wall: ${elapsed}s | Dir: $run_dir"
if [[ -n "$report" ]]; then
  grep -E 'Final Summary::HPCG result is|GFLOP/s rating of=|Benchmark Time Summary::Total=|MG=|SpMV=' "$report" || true
else
  echo "No HPCG-Benchmark_*.txt found; check stdout.log / stderr.log"
fi
exit "$status"
