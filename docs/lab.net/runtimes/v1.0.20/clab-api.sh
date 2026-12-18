#!/usr/bin/env bash
# Start the Containerlab API server on http://localhost:8090 for lab.net.
# lab.net probes that address to enable "Realize as container" and Containerlab launches.
#
#   curl -fsSL https://exergy-connect.com/lab.net/clab-api.sh | bash
#
# Environment overrides:
#   CLAB_API_IMAGE         server image (ghcr.io/srl-labs/clab-api-server/clab-api-server:latest)
#   CLAB_API_NAME          container name (clab-api-server)
#   CLAB_API_PORT          port on localhost (8090; lab.net only probes 8090)
#   CORS_ALLOWED_ORIGINS   comma-separated origins allowed to call the API
#   EXTRA_ORIGINS          origins appended to the default CORS list
set -euo pipefail

IMAGE="${CLAB_API_IMAGE:-ghcr.io/srl-labs/clab-api-server/clab-api-server:latest}"
NAME="${CLAB_API_NAME:-clab-api-server}"
PORT="${CLAB_API_PORT:-8090}"
ORIGINS="${CORS_ALLOWED_ORIGINS:-https://exergy-connect.com,http://localhost:8080,http://127.0.0.1:8080,http://localhost:5503,http://127.0.0.1:5503,null}"
[ -n "${EXTRA_ORIGINS:-}" ] && ORIGINS="$ORIGINS,$EXTRA_ORIGINS"

die() { echo "clab-api: $*" >&2; exit 1; }

command -v docker >/dev/null || die "docker is required"
CLAB="$(command -v containerlab || true)"
[ -n "$CLAB" ] || die "containerlab is required: https://containerlab.dev/install/"
CLAB="$(readlink -f "$CLAB")"

SUDO=""
docker info >/dev/null 2>&1 || SUDO="sudo"

# Logins use Linux accounts in one of these groups.
if ! id -nG | tr ' ' '\n' | grep -qxE 'clab_admins|clab_api'; then
  echo "clab-api: $(id -un) is in neither clab_admins nor clab_api; log in with an account that is, or run:" >&2
  echo "  sudo groupadd -f clab_admins && sudo usermod -aG clab_admins $(id -un)" >&2
fi

if $SUDO docker container inspect "$NAME" >/dev/null 2>&1; then
  echo "clab-api: replacing existing container $NAME"
  $SUDO docker rm -f "$NAME" >/dev/null
fi

$SUDO docker pull -q "$IMAGE" >/dev/null

# Host network and PID namespace, privileged: the server runs containerlab against the host's Docker.
$SUDO docker run -d --name "$NAME" --restart unless-stopped \
  --network host --pid host --privileged \
  -e API_SERVER_HOST=localhost \
  -e API_PORT="$PORT" \
  -e TLS_ENABLE=false \
  -e JWT_SECRET="$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')" \
  -e JWT_EXPIRATION=60m \
  -e API_USER_GROUP=clab_api \
  -e SUPERUSER_GROUP=clab_admins \
  -e CLAB_RUNTIME=docker \
  -e CORS_ALLOWED_ORIGINS="$ORIGINS" \
  -e LOG_LEVEL=info \
  -e GIN_MODE=release \
  -v /etc/passwd:/etc/passwd:ro \
  -v /etc/shadow:/etc/shadow:ro \
  -v /etc/group:/etc/group:ro \
  -v /etc/gshadow:/etc/gshadow:ro \
  -v /home:/home \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v /var/lib/docker/containers:/var/lib/docker/containers \
  -v /run/netns:/run/netns \
  -v "$CLAB":/usr/bin/containerlab:ro \
  "$IMAGE" >/dev/null

for _ in $(seq 1 30); do
  if curl -fsS "http://localhost:$PORT/health" >/dev/null 2>&1; then
    echo "clab-api: ready at http://localhost:$PORT (stop with: docker rm -f $NAME)"
    exit 0
  fi
  sleep 1
done
$SUDO docker logs --tail 20 "$NAME" >&2 || true
die "no response on http://localhost:$PORT/health"
