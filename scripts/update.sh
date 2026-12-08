#!/usr/bin/env bash
# Pin the latest patch releases of PHP 8.3-fpm (web/Dockerfile) and MariaDB 11.x
# (compose.yaml) by tag and digest. Files are rewritten only when a newer release exists.
#
# Usage:
#   scripts/update.sh           update files in place when needed
#   scripts/update.sh --check   report only; exit 10 if any update is available
#
# Exit codes: 0 up to date, 10 update available (--check only), 1 error
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DOCKERFILE="${DOCKERFILE:-$ROOT/web/Dockerfile}"
COMPOSE_YAML="${COMPOSE_YAML:-$ROOT/compose.yaml}"

# PHP settings
PHP_REPO="library/php"
PHP_MINOR="8.3"
PHP_VARIANT="fpm"
PHP_EXTENSIONS="pdo_mysql"

# MariaDB settings. MARIADB_SERIES limits the search, e.g. "11" or "11.4".
# With "11", the highest 11.x.y tag wins, which may cross minor series.
MARIADB_REPO="library/mariadb"
MARIADB_SERIES="${MARIADB_SERIES:-11}"

# Nginx settings. NGINX_SERIES limits the search, e.g. "1.27".
NGINX_REPO="library/nginx"
NGINX_SERIES="1.27"
NGINX_VARIANT="alpine"

CHECK_ONLY=0
[[ "${1:-}" == "--check" ]] && CHECK_ONLY=1
UPDATES=0

log() { echo "[update] $*" >&2; }

# Verify that the required tools are installed
for cmd in curl jq awk sed grep; do
  command -v "$cmd" >/dev/null 2>&1 || { log "Error: '$cmd' is required."; exit 1; }
done

# Return the highest tag of a repository that matches a regex, using the registry API (no pagination)
# Arguments: repository, unused filter, tag regex
latest_tag() {
  local repo="$1" re="$3" token
  token=$(curl -fsS --retry 3 -A "nakamal-update/1.0" \
    "https://auth.docker.io/token?service=registry.docker.io&scope=repository:${repo}:pull" \
    | jq -r '.token')
  curl -fsS --retry 3 -A "nakamal-update/1.0" -H "Authorization: Bearer ${token}" \
    "https://registry-1.docker.io/v2/${repo}/tags/list" \
    | jq -r '.tags[]' | grep -E "$re" | sort -V | tail -n 1 || true
}

# Return the digest of the multi-architecture index of an image, after validating its format
# Usage: image_digest <repo> <tag>   e.g. image_digest library/php 8.3.37-fpm
image_digest() {
  local repo="$1" tag="$2" token digest
  token=$(curl -fsS --retry 3 -A "nakamal-update/1.0" \
    "https://auth.docker.io/token?service=registry.docker.io&scope=repository:${repo}:pull" \
    | jq -r '.token')
  digest=$(curl -fsSI --retry 3 -A "nakamal-update/1.0" \
    -H "Authorization: Bearer ${token}" \
    -H "Accept: application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.oci.image.index.v1+json" \
    "https://registry-1.docker.io/v2/${repo}/manifests/${tag}" \
    | tr -d '\r' | awk -F': ' 'tolower($1)=="docker-content-digest" {print $2; exit}')
  [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || { log "Error: invalid digest for ${repo}:${tag}."; exit 1; }
  printf '%s' "$digest"
}

# Pin PHP in web/Dockerfile by replacing the whole file
update_php() {
  local tag image digest new_from current tmp
  tag=$(latest_tag "$PHP_REPO" "${PHP_MINOR}." "^${PHP_MINOR//./\\.}\\.[0-9]+-${PHP_VARIANT}\$")
  [[ -n "$tag" ]] || { log "Error: no ${PHP_MINOR}.x-${PHP_VARIANT} tag found."; exit 1; }

  image="php:${tag}"
  digest=$(image_digest "$PHP_REPO" "$tag")
  new_from="FROM ${image}@${digest}"
  current=$(grep -m1 '^FROM ' "$DOCKERFILE" 2>/dev/null || true)

  if [[ "$current" == "$new_from" ]]; then
    log "PHP up to date: ${image}"
    return 0
  fi

  UPDATES=$((UPDATES + 1))
  if (( CHECK_ONLY )); then
    log "PHP update available: ${image}@${digest}"
    return 0
  fi

  [[ -f "$DOCKERFILE" ]] || { log "Error: $DOCKERFILE not found. Create it first."; exit 1; }
  [[ "$(grep -c '^FROM ' "$DOCKERFILE")" -eq 1 ]] || { log "Error: expected one FROM line in $DOCKERFILE."; exit 1; }

  # Replace only the FROM line, so the rest of the Dockerfile is preserved
  tmp=$(mktemp "${DOCKERFILE}.XXXXXX")
  sed -E "s|^FROM .*|${new_from}|" "$DOCKERFILE" > "$tmp"
  chmod --reference="$DOCKERFILE" "$tmp"
  mv "$tmp" "$DOCKERFILE"
  log "PHP updated: ${image}@${digest}"
}

# Pin MariaDB in compose.yaml by rewriting its single "image: mariadb:" line
update_mariadb() {
  local tag image digest new_line current_line count tmp
  tag=$(latest_tag "$MARIADB_REPO" "${MARIADB_SERIES}." "^${MARIADB_SERIES//./\\.}\\.[0-9]+\\.[0-9]+\$")
  [[ -n "$tag" ]] || { log "Error: no MariaDB ${MARIADB_SERIES}.x.y tag found."; exit 1; }

  image="mariadb:${tag}"
  digest=$(image_digest "$MARIADB_REPO" "$tag")
  new_line="image: ${image}@${digest}"

  # Refuse to edit if the line is missing or duplicated, to avoid changing the wrong service
  count=$(grep -cE '^[[:space:]]*image: mariadb:' "$COMPOSE_YAML" || true)
  [[ "$count" -eq 1 ]] || { log "Error: expected one mariadb image line in compose.yaml, found ${count}."; exit 1; }

  current_line=$(grep -E '^[[:space:]]*image: mariadb:' "$COMPOSE_YAML" | sed 's/^[[:space:]]*//')
  if [[ "$current_line" == "$new_line" ]]; then
    log "MariaDB up to date: ${image}"
    return 0
  fi

  UPDATES=$((UPDATES + 1))
  if (( CHECK_ONLY )); then
    log "MariaDB update available: ${image}@${digest}"
    return 0
  fi

  # Keep the original indentation (group 1) and replace the rest of the line
  tmp=$(mktemp "${COMPOSE_YAML}.XXXXXX")
  sed -E "s|^([[:space:]]*)image: mariadb:[^[:space:]]*|\1${new_line}|" "$COMPOSE_YAML" > "$tmp"
  chmod --reference="$COMPOSE_YAML" "$tmp"
  mv "$tmp" "$COMPOSE_YAML"
  log "MariaDB updated: ${image}@${digest}"
}

# Pin Nginx in compose.yaml by rewriting its single "image: nginx:" line
update_nginx() {
  local tag image digest new_line current_line count tmp
  tag=$(latest_tag "$NGINX_REPO" "${NGINX_SERIES}." "^${NGINX_SERIES//./\\.}\\.[0-9]+-${NGINX_VARIANT}\$")
  [[ -n "$tag" ]] || { log "Error: no nginx ${NGINX_SERIES}.x-${NGINX_VARIANT} tag found."; exit 1; }

  image="nginx:${tag}"
  digest=$(image_digest "$NGINX_REPO" "$tag")
  new_line="image: ${image}@${digest}"

  # Refuse to edit if the line is missing or duplicated, to avoid changing the wrong service
  count=$(grep -cE '^[[:space:]]*image: nginx:' "$COMPOSE_YAML" || true)
  [[ "$count" -eq 1 ]] || { log "Error: expected one nginx image line in compose.yaml, found ${count}."; exit 1; }

  current_line=$(grep -E '^[[:space:]]*image: nginx:' "$COMPOSE_YAML" | sed 's/^[[:space:]]*//')
  if [[ "$current_line" == "$new_line" ]]; then
    log "Nginx up to date: ${image}"
    return 0
  fi

  UPDATES=$((UPDATES + 1))
  if (( CHECK_ONLY )); then
    log "Nginx update available: ${image}@${digest}"
    return 0
  fi

  # Keep the original indentation and replace the rest of the line
  tmp=$(mktemp "${COMPOSE_YAML}.XXXXXX")
  sed -E "s|^([[:space:]]*)image: nginx:[^[:space:]]*|\1${new_line}|" "$COMPOSE_YAML" > "$tmp"
  chmod --reference="$COMPOSE_YAML" "$tmp"
  mv "$tmp" "$COMPOSE_YAML"
  log "Nginx updated: ${image}@${digest}"
}

# Run both checks, then report the outcome
update_php
update_mariadb
update_nginx

if (( CHECK_ONLY )); then
  if (( UPDATES > 0 )); then
    log "${UPDATES} update(s) available."
    exit 10
  fi
  log "All pinned images are up to date."
  exit 0
fi

log "Done: ${UPDATES} file(s) updated."
