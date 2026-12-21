#!/usr/bin/env bash
# Control the nakamal stack in local (HTTP on 8080), online (HTTPS with
# Let's Encrypt) or test (HTTPS with a self-signed certificate) mode.
#
# Usage:
#   scripts/stack.sh start|stop|restart|status local|online|test
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

log() { echo "[stack] $*" >&2; }

usage() {
  echo "Usage: $0 start|stop|restart|status local|online|test" >&2
  exit 1
}

[[ $# -eq 2 ]] || usage
ACTION="$1"
MODE="$2"

# Choose the Compose files for the selected mode
case "$MODE" in
  local)
    FILES=(-f compose.yaml -f compose.local.yaml)
    ;;
  online)
    FILES=(-f compose.yaml)
    # Refuse to start online mode while the placeholder domain is still configured
    if grep -q 'votre\.domaine\.exemple' nginx/default.conf; then
      log "Error: nginx/default.conf still uses the placeholder domain. Set your real domain first."
      exit 1
    fi
    ;;
  test)
    # Overlay replaces the default.conf mount with nginx/test.conf and adds the certificates
    FILES=(-f compose.yaml -f compose.test.yaml)
    # Only start-type actions need the generated files to exist
    if [[ "$ACTION" == "start" || "$ACTION" == "restart" ]]; then
      for f in nginx/test.conf nginx/certs/selfsigned.crt nginx/certs/selfsigned.key; do
        if [[ ! -f "$f" ]]; then
          log "Error: $f is missing. Run scripts/deploy-online-test.sh first."
          exit 1
        fi
      done
    fi
    ;;
  *)
    usage
    ;;
esac

case "$ACTION" in
  start)
    # Creates or recreates containers whose configuration changed, so switching modes works
    scripts/gen-upstream-map.sh
    docker compose "${FILES[@]}" up -d
    ;;
  stop)
    docker compose "${FILES[@]}" stop
    ;;
  restart)
    # Full cycle so the network and container configuration are rebuilt
    docker compose "${FILES[@]}" down
    scripts/gen-upstream-map.sh
    docker compose "${FILES[@]}" up -d
    ;;
  status)
    docker compose "${FILES[@]}" ps
    ;;
  *)
    usage
    ;;
esac

log "$ACTION ($MODE) done."
