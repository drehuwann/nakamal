#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
CONTAINER="nginx"
UPSTREAM_SED="$REPO_ROOT/nginx/upstream-names.sed"
FOLLOW=false
OUTPUT=""
MAP=""

usage() {
    echo "Usage: $0 [-f|--follow] [-o|--output [FILE]] [-m|--map [FILE]]"
}

while (($#)); do
    case "$1" in
        -f|--follow)
            FOLLOW=true
            ;;
        -o|--output)
            if [[ $# -ge 2 && "$2" != -* ]]; then
                OUTPUT="$2"
                shift
            else
                OUTPUT="$REPO_ROOT/nginx/logs/lastlog.txt"
            fi
            ;;
        -m|--map)
            if [[ $# -ge 2 && "$2" != -* ]]; then
                MAP="$2"
                shift
            else
                MAP="$REPO_ROOT/nginx/logs/ip-map.tsv"
            fi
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
command -v sed >/dev/null || exit 1

# Internal upstream addresses must be replaced before any IP masking runs.
if [[ ! -f "$UPSTREAM_SED" ]]; then
    echo "ERROR: missing $UPSTREAM_SED, run scripts/gen-upstream-map.sh first" >&2
    exit 1
fi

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
    mkdir -p "$(dirname "$OUTPUT")"
    exec 3>"$OUTPUT" || exit 1
else
    exec 3>&1
fi

if [[ -n "$MAP" ]]; then
    mkdir -p "$(dirname "$MAP")"
    (umask 077; : > "$MAP")
fi

STATUS=0
(cd "$REPO_ROOT" && docker compose "${DOCKER_ARGS[@]}") |
# Step 1: replace internal upstream addresses with container names.
# -u keeps the stream unbuffered for --follow.
sed -u -f "$UPSTREAM_SED" |
# Step 2: mask public client IPs and the host IP.
awk -v host="$HOST_IP" -v mapout="$MAP" '

BEGIN {
    count = 1
    count6 = 0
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
        if (mapout != "") { print map[ip] "\t" ip >> mapout; close(mapout) }
        count++
    }

    return map[ip]
}

function is_public6(ip,   l) {
    l = tolower(ip)
    if (l == "::" || l == "::1") return 0        # unspecified, loopback
    if (l ~ /^fe[89ab]/) return 0                # link-local fe80::/10
    if (l ~ /^f[cd]/) return 0                   # unique local fc00::/7
    if (l ~ /^ff/) return 0                      # multicast
    if (l ~ /^2001:0?db8:/) return 0             # documentation 2001:db8::/32
    return 1
}

function valid_ipv6(ip,   tmp, n, k, g, i) {
    tmp = ip
    n = gsub(/::/, "&", tmp)                     # count "::" occurrences
    if (n > 1 || ip ~ /:::/) return 0
    k = split(ip, g, ":")
    if (n == 0 && k != 8) return 0
    if (n == 1 && k > 9) return 0
    for (i = 1; i <= k; i++)
        if (g[i] != "" && (length(g[i]) > 4 || g[i] !~ /^[0-9a-fA-F]+$/))
            return 0
    return 1
}

function replacement6(ip) {
    if (!is_public6(ip))
        return ip
    if (!(ip in map6)) {
        count6++
        map6[ip] = "IPV6-" count6
        if (mapout != "") { print map6[ip] "\t" ip >> mapout; close(mapout) }
    }
    return map6[ip]
}

function mask6(s,   out, prefix, tok, rest) {
    out = ""
    while (match(s, /[0-9A-Fa-f:]*::[0-9A-Fa-f:]*|[0-9A-Fa-f]+(:[0-9A-Fa-f]+){7}/)) {
        prefix = substr(s, 1, RSTART - 1)
        tok = substr(s, RSTART, RLENGTH)
        rest = substr(s, RSTART + RLENGTH)
        out = out prefix (valid_ipv6(tok) ? replacement6(tok) : tok)
        s = rest
    }
    return out s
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
        # and version numbers after a product token (e.g. Chrome/131.0.6778.85)
        if (prefix ~ /[0-9.]$/ || prefix ~ /[A-Za-z]\/$/ || rest ~ /^\.?[0-9]/) {
            result = result prefix ip
            line = rest
            continue
        }

        result = result prefix replacement(ip)
        line = rest
    }

    print mask6(result line)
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
