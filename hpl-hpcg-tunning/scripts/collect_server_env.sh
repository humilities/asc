#!/usr/bin/env bash
set -euo pipefail

out=${1:-server_environment.txt}
mkdir -p "$(dirname "$out")"

{
  printf 'Timestamp: '; date -Is
  printf 'Host: '; hostname
  printf 'Working directory: %s\n' "$PWD"
  printf 'Inside Docker: %s\n' "$( [[ -f /.dockerenv ]] && echo yes || echo no )"
  printf 'Job ID: %s\n' "${SLURM_JOB_ID:-none}"
  printf 'HPL_BIN: %s\nHPCG_BIN: %s\n' "${HPL_BIN:-unset}" "${HPCG_BIN:-unset}"

  for cmd in uname lscpu free swapon numactl mpirun mpicc gcc g++ gfortran clang nvcc docker nvidia-smi rocminfo; do
    printf '\n===== %s =====\n' "$cmd"
    if ! command -v "$cmd" >/dev/null 2>&1; then
      printf 'unavailable\n'
      continue
    fi
    case "$cmd" in
      uname) uname -a ;;
      lscpu) lscpu ;;
      free) free -h ;;
      swapon) swapon --show || true ;;
      numactl) numactl --hardware ;;
      mpirun|mpicc|gcc|g++|gfortran|clang|nvcc) "$cmd" --version 2>&1 | head -n 4 || true ;;
      docker)
        docker --version 2>&1 || true
        docker info --format 'DockerRootDir={{.DockerRootDir}}' 2>&1 || true
        ;;
      nvidia-smi)
        nvidia-smi -L || true
        printf '\n--- nvidia-smi summary ---\n'
        nvidia-smi --query-gpu=index,name,pci.bus_id,memory.total,power.limit,driver_version --format=csv || true
        printf '\n--- nvidia-smi topo -m ---\n'
        nvidia-smi topo -m || true
        ;;
      rocminfo) rocminfo 2>&1 | head -n 45 || true ;;
    esac
  done

  if command -v module >/dev/null 2>&1; then
    printf '\n===== modules =====\n'
    module list 2>&1 || true
  fi

  for bin in "${HPL_BIN:-}" "${HPCG_BIN:-}"; do
    [[ -n "$bin" ]] || continue
    printf '\n===== %s =====\n' "$bin"
    if [[ -x "$bin" ]]; then
      command -v sha256sum >/dev/null && sha256sum "$bin"
      command -v ldd >/dev/null && ldd "$bin" || true
    else
      printf 'missing or not executable\n'
    fi
  done
} >"$out" 2>&1

printf 'Saved %s\n' "$out"
