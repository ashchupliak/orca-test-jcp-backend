#!/usr/bin/env bash
set -euo pipefail

# Detect platform architecture
ARCH=$(uname -m)
case "$ARCH" in
  x86_64|amd64)
    DEFAULT_PLATFORM="linux_x64"
    ;;
  aarch64|arm64)
    DEFAULT_PLATFORM="linux_aarch64"
    ;;
  *)
    echo "Unsupported architecture: $ARCH" >&2
    exit 1
    ;;
esac

# Config (use bash assignments; allow env overrides)
FLEET_DOCKER_PLATFORM="${FLEET_DOCKER_PLATFORM:-$DEFAULT_PLATFORM}"
FLEET_VERSION="${FLEET_VERSION:-261.28}"

# Pull Docker image with retry logic
DOCKER_IMAGE="registry.jetbrains.team/p/fleet/docker/air-workspace-${FLEET_DOCKER_PLATFORM}:${FLEET_VERSION}"
MAX_ATTEMPTS=5
DELAY=2
ATTEMPT=1

echo "Pulling Docker image: $DOCKER_IMAGE" >&2

while [ $ATTEMPT -le $MAX_ATTEMPTS ]; do
    echo "Pull attempt $ATTEMPT/$MAX_ATTEMPTS" >&2
    if docker pull "$DOCKER_IMAGE" 2>&1; then
        echo "Docker image pulled successfully" >&2
        break
    fi
    if [ $ATTEMPT -lt $MAX_ATTEMPTS ]; then
        echo "Pull failed, retrying in ${DELAY}s..." >&2
        sleep $DELAY
        DELAY=$((DELAY * 2))
    fi
    ATTEMPT=$((ATTEMPT + 1))
done

# Verify the image was pulled
if ! docker image inspect "$DOCKER_IMAGE" >/dev/null 2>&1; then
    echo "ERROR: Failed to pull Air Workspace Docker image after multiple attempts" >&2
    exit 1
fi

echo "Fleet Docker image ready: $DOCKER_IMAGE" >&2
