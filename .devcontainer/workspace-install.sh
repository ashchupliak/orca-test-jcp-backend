#!/usr/bin/env bash
set -euo pipefail

# --- Configuration ---
DOCKER_REGISTRY="registry.jetbrains.team"
WORKSPACE_JSON="/workspace/air-workspace.json"

# --- Functions ---
detect_platform() {
  case "$(uname -m)" in
    x86_64|amd64)   echo "linux_x64" ;;
    aarch64|arm64)  echo "linux_aarch64" ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
  esac
}

docker_login() {
  if [ -n "${JB_SPACE_CLIENT_ID:-}" ] && [ -n "${JB_SPACE_CLIENT_SECRET:-}" ]; then
    echo "Logging in to $DOCKER_REGISTRY..." >&2
    echo "$JB_SPACE_CLIENT_SECRET" | docker login "$DOCKER_REGISTRY" --username "$JB_SPACE_CLIENT_ID" --password-stdin
  else
    echo "Set JB_SPACE_CLIENT_ID and JB_SPACE_CLIENT_SECRET environment variables if pull fails." >&2
    exit 1
  fi
}

get_version_from_json() {
  if [ ! -f "$WORKSPACE_JSON" ]; then
    echo "ERROR: $WORKSPACE_JSON not found" >&2
    exit 1
  fi
  
  local version=$(jq -r '.version' "$WORKSPACE_JSON")
  if [ -z "$version" ] || [ "$version" = "null" ]; then
    echo "ERROR: Failed to read version from $WORKSPACE_JSON" >&2
    exit 1
  fi
  
  echo "$version"
}

pull_with_retry() {
  local delay=2
  for attempt in {1..5}; do
    echo "Pull attempt $attempt/5: $1" >&2
    if docker pull "$1" 2>&1; then
      echo "Docker image pulled successfully" >&2
      return 0
    fi
    [ $attempt -lt 5 ] && echo "Pull failed, retrying in ${delay}s..." >&2 && sleep $delay
    delay=$((delay * 2))
  done
  return 1
}

install_fleet_launcher() {
  echo "Extracting fleet-launcher from Docker image..." >&2
  local container_id=$(docker create "$1")
  docker cp "$container_id:/usr/local/bin/fleet-launcher" /tmp/fleet-launcher
  docker rm "$container_id"
  sudo mv /tmp/fleet-launcher /usr/local/bin/fleet-launcher
  sudo chmod +x /usr/local/bin/fleet-launcher
}

# --- Main Logic ---

echo "Fixing Docker socket permissions..." >&2
sudo chmod 666 /var/run/docker.sock

#docker_login

# Determine Platform and Image details
FLEET_DOCKER_PLATFORM="${FLEET_DOCKER_PLATFORM:-$(detect_platform)}"
REPOSITORY="p/fleet/docker-public/air-workspace-$FLEET_DOCKER_PLATFORM"
FLEET_VERSION="${FLEET_VERSION:-$(get_version_from_json)}"
DOCKER_IMAGE="$DOCKER_REGISTRY/$REPOSITORY:$FLEET_VERSION"

echo "Using Air Workspace version: $FLEET_VERSION" >&2

# Pull and Verify
if ! pull_with_retry "$DOCKER_IMAGE"; then
  echo "ERROR: Failed to pull Air Workspace Docker image after multiple attempts" >&2
  exit 1
fi

if ! docker image inspect "$DOCKER_IMAGE" >/dev/null 2>&1; then
  echo "ERROR: Image inspection failed" >&2
  exit 1
fi

# Finalize Installation
install_fleet_launcher "$DOCKER_IMAGE"
echo "Fleet launcher installed at /usr/local/bin/fleet-launcher" >&2
