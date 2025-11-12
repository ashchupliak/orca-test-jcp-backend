#!/usr/bin/env bash
set -euo pipefail

# Get the GID of the Docker socket
DOCKER_SOCK_GID=$(stat -c '%g' /var/run/docker.sock 2>/dev/null || echo "0")

echo "Docker socket GID: $DOCKER_SOCK_GID" >&2

# If GID is 0 (root), just make the socket accessible
if [ "$DOCKER_SOCK_GID" = "0" ]; then
    echo "Docker socket is owned by root group, adjusting permissions..." >&2
    sudo chmod 666 /var/run/docker.sock
else
    # Create or update docker group with the correct GID
    if ! getent group docker > /dev/null 2>&1; then
        sudo groupadd -g "$DOCKER_SOCK_GID" docker
    else
        CURRENT_DOCKER_GID=$(getent group docker | cut -d: -f3)
        if [ "$CURRENT_DOCKER_GID" != "$DOCKER_SOCK_GID" ]; then
            sudo groupmod -g "$DOCKER_SOCK_GID" docker
        fi
    fi

    # Add current user to docker group
    sudo usermod -aG docker "$(whoami)"

    # Change ownership to ensure socket is accessible
    sudo chown root:docker /var/run/docker.sock
    sudo chmod 660 /var/run/docker.sock
fi

echo "Docker socket permissions fixed" >&2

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

JB_SPACE_CLIENT_ID="Paige.Wen"
JB_SPACE_CLIENT_SECRET="eyJhbGciOiJSUzUxMiJ9.eyJzdWIiOiIzMWFjS24zdlpFV08iLCJhdWQiOiJjaXJjbGV0LXdlYi11aSIsIm9yZ0RvbWFpbiI6ImpldGJyYWlucyIsIm5hbWUiOiJQYWlnZS5XZW4iLCJpc3MiOiJodHRwczovL2pldGJyYWlucy50ZWFtIiwicGVybV90b2tlbiI6IjVPSFpIMVRPWDE1IiwicHJpbmNpcGFsX3R5cGUiOiJVU0VSIiwiaWF0IjoxNzYyODY3Njc2fQ.JsyBBP2KjRwvLKHlj-hUwvGvVWBxW56DTPM6FV-3qC4R40QJc9K1cxyblNuAPtzvsaIQpyD0vFqDktIYPSI2rERQhTsJr4Or_nHbfw8KdssT2BpH1sA7QGqrUlOISnaUUqG_31-JQgU_tH7EMwz_Wgc3TtWUylLVQhAv6al_fDU"

# Docker registry authentication (if credentials are provided)
DOCKER_REGISTRY="registry.jetbrains.team"
if [ -n "${JB_SPACE_CLIENT_ID:-}" ] && [ -n "${JB_SPACE_CLIENT_SECRET:-}" ]; then
    echo "Logging in to $DOCKER_REGISTRY..." >&2
    echo "$JB_SPACE_CLIENT_SECRET" | docker login "$DOCKER_REGISTRY" --username "$JB_SPACE_CLIENT_ID" --password-stdin
elif [ -n "${JETBRAINS_REGISTRY_TOKEN:-}" ]; then
    echo "Logging in to $DOCKER_REGISTRY with token..." >&2
    echo "$JETBRAINS_REGISTRY_TOKEN" | docker login "$DOCKER_REGISTRY" --username token --password-stdin
else
    echo "WARNING: No JetBrains registry credentials provided. Attempting anonymous pull..." >&2
    echo "Set JB_SPACE_CLIENT_ID and JB_SPACE_CLIENT_SECRET environment variables if pull fails." >&2
fi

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