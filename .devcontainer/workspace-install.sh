#!/usr/bin/env bash
set -euo pipefail

# make Docker socket accessible
echo "Fixing Docker socket permissions..." >&2
sudo chmod 666 /var/run/docker.sock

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

# Docker registry authentication (if credentials are provided)
FLEET_DOCKER_PLATFORM="${FLEET_DOCKER_PLATFORM:-$DEFAULT_PLATFORM}"
DOCKER_REGISTRY="registry.jetbrains.team"
REPOSITORY="p/fleet/docker/air-workspace-$FLEET_DOCKER_PLATFORM"

if [ -n "${JB_SPACE_CLIENT_ID:-}" ] && [ -n "${JB_SPACE_CLIENT_SECRET:-}" ]; then
    echo "Logging in to $DOCKER_REGISTRY..." >&2
    echo "$JB_SPACE_CLIENT_SECRET" | docker login "$DOCKER_REGISTRY" --username "$JB_SPACE_CLIENT_ID" --password-stdin
else
    echo "Set JB_SPACE_CLIENT_ID and JB_SPACE_CLIENT_SECRET environment variables if pull fails." >&2
    exit 1
fi

# 2. Fetch the list of tags
TAGS=$(curl -s -H "Authorization: Bearer $JB_SPACE_CLIENT_SECRET" \
  "https://$DOCKER_REGISTRY/v2/$REPOSITORY/tags/list" | jq -r '.tags[]')

# 3. Find the newest tag
# This sorts by version number (assuming SemVer-like formatting)
LATEST_TAG=$(echo "$TAGS" | sort -V | tail -n 1)

FLEET_VERSION="${FLEET_VERSION:-$LATEST_TAG}"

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

# Extract fleet-launcher from the Docker image
echo "Extracting fleet-launcher from Docker image..." >&2
TEMP_CONTAINER=$(docker create "$DOCKER_IMAGE")
docker cp "$TEMP_CONTAINER:/usr/local/bin/fleet-launcher" /tmp/fleet-launcher
docker rm "$TEMP_CONTAINER"

# Install the launcher
sudo mv /tmp/fleet-launcher /usr/local/bin/fleet-launcher
sudo chmod +x /usr/local/bin/fleet-launcher

echo "Fleet launcher installed at /usr/local/bin/fleet-launcher" >&2
