#!/usr/bin/env bash
set -euo pipefail

# Launch an interactive GPU-enabled Docker container for ASC HPL/HPCG tuning.
# Override defaults via environment variables:
#   IMAGE=nvcr.io/nvidia/hpc-benchmarks:24.09 WORK_DIR=~/asc-week2 ./start_docker.sh

IMAGE=${IMAGE:-nvidia/cuda:12.6.0-base-ubuntu22.04}
WORK_DIR=${WORK_DIR:-$PWD}
CONTAINER_NAME=${CONTAINER_NAME:-asc-week2-tuning}
PULL_POLICY=${PULL_POLICY:-missing}

mkdir -p "$WORK_DIR"
WORK_DIR=$(cd "$WORK_DIR" && pwd -P)

echo "Launching container '$CONTAINER_NAME'"
echo "  Image    : $IMAGE"
echo "  Work dir : $WORK_DIR -> /workspace"
echo "  IPC      : host (avoids 64MB /dev/shm MPI/GPU bottleneck)"

exec docker run --rm -it \
  --name "$CONTAINER_NAME" \
  --pull="$PULL_POLICY" \
  --gpus all \
  --ipc=host \
  --ulimit memlock=-1 \
  --ulimit stack=67108864 \
  -v "$WORK_DIR:/workspace" \
  -w /workspace \
  "$IMAGE" \
  bash
