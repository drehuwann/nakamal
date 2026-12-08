#!/usr/bin/env bash
# Control the nakamal stack in local (HTTP on 8080) or online (HTTPS) mode.
#
# Usage:
#   scripts/stack.sh start|stop|restart|status local|online
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

log() { echo "[stack] $*" >&2; }

usage() {
  echo "Usage: $0 start|stop|restart|status local|online" >&2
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
  *)
    usage
    ;;
esac

case "$ACTION" in
  start)
    # Creates or recreates containers whose configuration changed, so switching modes works
    docker compose "${FILES[@]}" up -d
    ;;
  stop)
    docker compose "${FILES[@]}" stop
    ;;
  restart)
    # Full cycle so the network and container configuration are rebuilt
    docker compose "${FILES[@]}" down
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
