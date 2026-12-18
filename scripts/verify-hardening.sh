#!/usr/bin/env bash
# scripts/verify-hardening.sh
# Usage: scripts/verify-hardening.sh local|online|test|all [host]
set -euo pipefail

MODE="${1:-}"
HOST="${2:-localhost}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ACME_DIR="$SCRIPT_DIR/../certbot/www/.well-known/acme-challenge"
PASS=0
FAIL=0
BASE=""
CURL_OPTS=()
PLAIN_BASE=""
NO_HOST_EXPECTED=""

pass() { echo "PASS $1"; PASS=$((PASS + 1)); }
fail() { echo "FAIL $1"; FAIL=$((FAIL + 1)); }

status() { curl -s "${CURL_OPTS[@]}" -o /dev/null -w '%{http_code}' "$BASE$1" || true; }

check_acme_probe() {
    local token="verify-probe-$$"
    local file="$ACME_DIR/$token"
    mkdir -p "$ACME_DIR"
    echo "probe" > "$file"
    check_status "acme challenge served, not blocked" 200 "/.well-known/acme-challenge/$token"
    rm -f "$file"
}

check_no_host() {
    local actual
    actual="$(curl -s --http1.0 --header 'Host:' -o /dev/null -w '%{http_code}' "$PLAIN_BASE/" || true)"
    if [[ "$actual" == "$NO_HOST_EXPECTED" ]]; then
        pass "no-Host request on port 80 returns $NO_HOST_EXPECTED"
    else
        fail "no-Host request on port 80 (expected $NO_HOST_EXPECTED, got $actual)"
    fi
}

check_status() {
    local desc="$1" expected="$2" path="$3" actual
    actual="$(status "$path")"
    if [[ "$actual" == "$expected" ]]; then
        pass "$desc"
    else
        fail "$desc (expected $expected, got $actual)"
    fi
}

check_header() {
    local desc="$1" pattern="$2" headers="$3"
    if grep -qiE "$pattern" <<<"$headers"; then pass "$desc"; else fail "$desc"; fi
}

run_mode() {
    local mode="$1" path headers burst limited
    case "$mode" in
        local)
            BASE="http://${HOST}:8080"; CURL_OPTS=()
            PLAIN_BASE="http://${HOST}:8080"; NO_HOST_EXPECTED="000" ;;
        online)
            BASE="https://${HOST}"; CURL_OPTS=()
            PLAIN_BASE="http://${HOST}"; NO_HOST_EXPECTED="000" ;;
        test)
            BASE="https://${HOST}"; CURL_OPTS=(-k)
            PLAIN_BASE="http://${HOST}"; NO_HOST_EXPECTED="301" ;;
        *)      echo "unknown mode: $mode" >&2; return 2 ;;
    esac
    echo "== mode: $mode ($BASE) =="

    check_status "front page returns 200" 200 /
    check_status "unknown path returns 404" 404 /no-such-path

    for path in /.env /.git/config /db/schema.sql /scripts/stack.sh \
                /compose.yaml /nginx/default.conf /web/php/hardening.ini \
                /README.md /debug.log /backup.bak; do
        check_status "blocked: $path" 404 "$path"
    done

    check_acme_probe
    check_no_host
    headers="$(curl -s "${CURL_OPTS[@]}" -D - -o /dev/null "$BASE/" | tr -d '\r' || true)"
    check_header "x-content-type-options present" '^x-content-type-options: nosniff$' "$headers"
    check_header "content-security-policy present" '^content-security-policy:' "$headers"
    check_header "referrer-policy present" '^referrer-policy:' "$headers"
    check_header "server header hides version" '^server: nginx$' "$headers"

    sleep 2  # let the limit_req bucket refill after the checks above
    burst="$(seq 40 | xargs -P 40 -I{} curl -s "${CURL_OPTS[@]}" -o /dev/null -w '%{http_code}\n' "$BASE/" || true)"
    limited="$(grep -c '^429$' <<<"$burst" || true)"
    if [[ "$limited" -ge 1 ]]; then
        pass "rate limit returns 429 ($limited of 40)"
    else
        fail "rate limit returns no 429"
    fi
}

case "$MODE" in
    local|online|test)
        run_mode "$MODE"
        ;;
    all)
        SKIPPED=0
        for m in local test online; do
            if ! out="$("$SCRIPT_DIR/stack.sh" restart "$m" 2>&1)"; then
                echo "SKIP $m: $(tail -n1 <<<"$out")"
                SKIPPED=$((SKIPPED + 1))
                continue
            fi
            sleep 5
            run_mode "$m"
        done
        echo "Skipped modes: $SKIPPED"
        ;;
    *)
        echo "usage: $0 local|online|test|all [host]" >&2
        exit 2
        ;;
esac

echo "Passed: $PASS  Failed: $FAIL"
[[ "$FAIL" -eq 0 ]]
