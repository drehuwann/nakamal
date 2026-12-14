#!/usr/bin/env bash
# TODO ipv6 support
# TODO output separately ip correspondance table.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONTAINER="nginx"
FOLLOW=false
OUTPUT=""

usage() {
    echo "Usage: $0 [-f|--follow] [-o|--output FILE]"
}

while (($#)); do
    case "$1" in
        -f|--follow)
            FOLLOW=true
            ;;
        -o|--output)
            [[ $# -ge 2 ]] || { usage >&2; exit 1; }
            OUTPUT="$2"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 1
            ;;
    esac
    shift
done

command -v docker >/dev/null || exit 1
command -v curl >/dev/null || exit 1
command -v awk >/dev/null || exit 1

HOST_IP="$(curl -4 -fsS --max-time 5 https://ifconfig.me || true)"

echo "Host public IP detection: ${HOST_IP:+OK}" >&2
echo "Collecting nginx logs..." >&2

DOCKER_ARGS=(logs --no-color)

if [[ "$FOLLOW" == true ]]; then
    DOCKER_ARGS+=(--follow)
fi

DOCKER_ARGS+=("$CONTAINER")

# Output redirection
if [[ -n "$OUTPUT" ]]; then
    exec 3>"$OUTPUT" || exit 1
else
    exec 3>&1
fi

STATUS=0
(cd "$PROJECT_DIR" && docker compose "${DOCKER_ARGS[@]}") |
awk -v host="$HOST_IP" '

BEGIN {
    count = 1
}

function is_public(ip, p, a, b, c, d) {
    split(ip, p, ".")

    a = p[1] + 0
    b = p[2] + 0
    c = p[3] + 0
    d = p[4] + 0

    if (length(p[1]) > 3 || length(p[2]) > 3 ||
        length(p[3]) > 3 || length(p[4]) > 3)
        return 0

    if (a > 255 || b > 255 || c > 255 || d > 255)
        return 0

    if (a == 0 || a == 10 || a == 127 || a >= 224)
        return 0

    if (a == 169 && b == 254)
        return 0

    if (a == 172 && b >= 16 && b <= 31)
        return 0

    if (a == 192 && b == 168)
        return 0

    if (a == 100 && b >= 64 && b <= 127)
        return 0

    if (a == 192 && b == 0 && (c == 0 || c == 2))
        return 0

    if (a == 198 && (b == 18 || b == 19))
        return 0

    if (a == 198 && b == 51 && c == 100)
        return 0

    if (a == 203 && b == 0 && c == 113)
        return 0

    return 1
}

function replacement(ip) {
    if (host != "" && ip == host)
        return "HOST.HOST.HOST.HOST"

    if (!is_public(ip))
        return ip

    if (!(ip in map)) {
        map[ip] = "IP" count ".IP" count ".IP" count ".IP" count
        count++
    }

    return map[ip]
}

{
    line = $0
    result = ""

    # Split original line into alternating IP and non-IP pieces.
    # Replacement strings are never scanned again.

    while (match(line, /[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
        prefix = substr(line, 1, RSTART - 1)
        ip = substr(line, RSTART, RLENGTH)
        rest = substr(line, RSTART + RLENGTH)

        # Skip fragments of longer dotted numbers (e.g. 11.2.3.4.5)
        if (prefix ~ /[0-9.]$/ || rest ~ /^\.?[0-9]/) {
            result = result prefix ip
            line = rest
            continue
        }

        result = result prefix replacement(ip)
        line = rest
    }

    print result line
    fflush()
}
' >&3 || STATUS=$?

exec 3>&-

# Ctrl-C while following is a normal stop, not an error
if (( STATUS != 0 && STATUS != 130 )); then
    echo "ERROR: log pipeline exited with status $STATUS" >&2
    exit "$STATUS"
fi

echo "Finished." >&2
