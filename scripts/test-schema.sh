#!/usr/bin/env bash
set -Eeuo pipefail

# Locate project root from the script location
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel)"

cd "$PROJECT_ROOT"

CONTAINER="nakamal-schema-test"
DB="nakamal_test"
ROOT_PASSWORD="NakamalSchemaTest-Only-2026"

db() {
    docker exec -i "$CONTAINER" mariadb \
        -uroot -p"$ROOT_PASSWORD" "$DB" "$@"
}

PASS=0
FAIL=0

ok() {
    local label="$1"
    shift
    if db -e "$*" >/dev/null 2>&1; then
        printf '  PASS  %s\n' "$label"
        ((PASS+=1))
    else
        printf '  FAIL  %s\n' "$label"
        ((FAIL+=1))
    fi
}

reject() {
    local label="$1"
    shift
    if ! db -e "$*" >/dev/null 2>&1; then
        printf '  PASS  %s (rejected)\n' "$label"
        ((PASS+=1))
    else
        printf '  FAIL  %s (unexpectedly accepted)\n' "$label"
        ((FAIL+=1))
    fi
}

echo "== Recreating test database =="

docker exec -i "$CONTAINER" mariadb \
    -uroot -p"$ROOT_PASSWORD" <<SQL
DROP DATABASE IF EXISTS $DB;
CREATE DATABASE $DB CHARACTER SET utf8mb4;
SQL

docker exec -i "$CONTAINER" mariadb \
    -uroot -p"$ROOT_PASSWORD" "$DB" < db/schema.sql

echo "== Checking schema =="

TRIGGERS=$(db -N -e "SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA='$DB';")
TABLES=$(db -N -e "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='$DB' AND TABLE_TYPE='BASE TABLE';")

echo "  Tables: $TABLES"
echo "  Triggers: $TRIGGERS"

if [[ "$TRIGGERS" != "13" ]]; then
    echo "FAIL: Expected 13 triggers"
    exit 1
fi

echo "== Creating fixtures =="

db <<'SQL'
INSERT INTO users (login, password_hash, email, operator_status)
VALUES
('alice', 'test_hash', 'alice@test.invalid', 'approved'),
('bob',   'test_hash', 'bob@test.invalid',   'approved'),
('charlie','test_hash','charlie@test.invalid','none');

INSERT INTO nakamals
    (name, address, latitude, longitude, owner_user_id)
VALUES
    ('Test Nakamal', 'Nouméa', -22.2558, 166.4580, 1);
SQL

echo "== Operator restrictions =="

reject "Owner cannot comment" \
"INSERT INTO comments (nakamal_id,user_id,body) VALUES (1,1,'Test')"

reject "Owner cannot rate" \
"INSERT INTO ratings (nakamal_id,user_id,score) VALUES (1,1,5)"

reject "Owner cannot vote" \
"INSERT INTO votes (user_id,comment_id,value) VALUES (1,1,1)"

echo "== Manager authorization =="

reject "Unapproved user cannot become manager" \
"INSERT INTO nakamal_managers (nakamal_id,user_id) VALUES (1,3)"

ok "Approved user can become manager" \
"INSERT INTO nakamal_managers (nakamal_id,user_id) VALUES (1,2)"

reject "Owner cannot also become manager" \
"INSERT INTO nakamal_managers (nakamal_id,user_id) VALUES (1,1)"

echo "== Comment and rating permissions =="

ok "Ordinary user can comment" \
"INSERT INTO comments (nakamal_id,user_id,body) VALUES (1,3,'Good welcome')"

ok "Ordinary user can rate" \
"INSERT INTO ratings (nakamal_id,user_id,score) VALUES (1,3,5)"

ok "Ordinary user can vote" \
"INSERT INTO votes (user_id,comment_id,value) VALUES (3,1,1)"

reject "Manager cannot comment" \
"INSERT INTO comments (nakamal_id,user_id,body) VALUES (1,2,'Manager comment')"

reject "Manager cannot rate" \
"INSERT INTO ratings (nakamal_id,user_id,score) VALUES (1,2,4)"

reject "Manager cannot vote" \
"INSERT INTO votes (user_id,comment_id,value) VALUES (2,1,-1)"

echo "== Ownership restrictions =="

reject "Unapproved user cannot become owner" \
"UPDATE nakamals SET owner_user_id=3 WHERE id=1"

reject "Manager cannot become owner without removing manager link" \
"UPDATE nakamals SET owner_user_id=2 WHERE id=1"

reject "Owner status cannot be revoked" \
"UPDATE users SET operator_status='none' WHERE id=1"

echo "== Results =="

echo "PASS: $PASS"
echo "FAIL: $FAIL"

if (( FAIL > 0 )); then
    exit 1
fi

echo "All tests passed."
