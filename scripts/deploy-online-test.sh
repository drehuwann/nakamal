#!/usr/bin/env bash
# scripts/deploy-online-test.sh
# Deploys the online (HTTPS) test stack with a self-signed certificate
# issued for the current public IPv4 address, then prints router instructions.
set -euo pipefail

# Run from the repository root, whatever directory the script was called from.
cd "$(dirname "$0")/.."

CERT_DIR="nginx/certs"
CERT="$CERT_DIR/selfsigned.crt"
KEY="$CERT_DIR/selfsigned.key"
NGINX_CONF="nginx/test.conf"          # was nginx/default.conf
COMPOSE_TEST="compose.test.yaml"      # new

# ---------------------------------------------------------------
# 1. Detect the public IPv4 address.
#    -4: force IPv4, -f: fail on HTTP errors, -sS: silent but show errors,
#    --max-time: give up instead of hanging.
# ---------------------------------------------------------------
PUBLIC_IP="$(curl -4 -fsS --max-time 10 ifconfig.me)"

# Check that the answer is shaped like an IPv4 address (x.x.x.x).
if [[ ! "$PUBLIC_IP" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    echo "Error: unexpected response from ifconfig.me: '$PUBLIC_IP'" >&2
    exit 1
fi
echo "Public IP detected: $PUBLIC_IP"

# ---------------------------------------------------------------
# 2. Check the merged Compose configuration: certificates mounted
#    and ports 80/443 published. The script doesn't edit YAML, it only verifies.
# ---------------------------------------------------------------
MERGED="$(docker compose -f compose.yaml -f "$COMPOSE_TEST" config)"

if ! grep -q "nginx/certs" <<< "$MERGED"; then
    echo "Error: nginx does not mount ./nginx/certs (check $COMPOSE_TEST)." >&2
    exit 1
fi

for port in 80 443; do
    if ! grep -q "published: \"$port\"" <<< "$MERGED"; then
        echo "Error: port $port is not published by the nginx service." >&2
        exit 1
    fi
done
echo "Compose configuration OK: certificates mounted, ports 80 and 443 published."

# ---------------------------------------------------------------
# 3. Create the certificate only if it is missing or was issued
#    for a different IP (for example, after your ISP changed it).
# ---------------------------------------------------------------
mkdir -p "$CERT_DIR"

cert_ip=""
if [[ -f "$CERT" ]]; then
    # Read the IP from the certificate's SubjectAltName field.
    # "|| true" keeps set -e from stopping the script if nothing matches.
    cert_ip="$(openssl x509 -in "$CERT" -noout -ext subjectAltName 2>/dev/null \
        | grep -oE 'IP Address:[0-9.]+' | cut -d: -f2 || true)"
fi

if [[ "$cert_ip" != "$PUBLIC_IP" ]]; then
    echo "Generating self-signed certificate for $PUBLIC_IP..."
    openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
        -keyout "$KEY" -out "$CERT" \
        -subj "/CN=$PUBLIC_IP" \
        -addext "subjectAltName=IP:$PUBLIC_IP"
    # Only the owner may read the private key.
    chmod 600 "$KEY"
else
    echo "Existing certificate already matches $PUBLIC_IP; keeping it."
fi

# ---------------------------------------------------------------
# 4. Write the HTTPS Nginx config for test mode.
#    The quoted 'EOF' stops the shell from expanding $host, $uri, etc.
# ---------------------------------------------------------------
cat > "$NGINX_CONF" <<'EOF'
# HTTP: redirect everything to HTTPS.
server {
    listen 80;
    return 301 https://$host$request_uri;
}

# HTTPS: serve the app and pass PHP to php-fpm over FastCGI.
server {
    listen 443 ssl;
    http2 on;
    server_name _;

    ssl_certificate     /etc/nginx/certs/selfsigned.crt;
    ssl_certificate_key /etc/nginx/certs/selfsigned.key;
    ssl_protocols       TLSv1.2 TLSv1.3;

    root  /var/www/html;
    index index.php;
    client_max_body_size 1m;

    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }

    location ~ \.php$ {
        try_files $uri =404;
        fastcgi_pass 172.28.0.10:9000;
        fastcgi_index index.php;
        fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
        fastcgi_param HTTPS on;
        include fastcgi_params;
    }

    location ~ /\. {
        deny all;
    }
}
EOF
echo "Wrote $NGINX_CONF"

# ---------------------------------------------------------------
# 5. Restart the stack in test mode (self-signed HTTPS).
# ---------------------------------------------------------------
./scripts/stack.sh restart test

# ---------------------------------------------------------------
# 6. Verify HTTPS locally. -k skips trust checks because the
#    certificate is self-signed. Localhost avoids router hairpin issues.
# ---------------------------------------------------------------
echo "Checking HTTPS on localhost..."
if code="$(curl -skf -o /dev/null -w '%{http_code}' https://127.0.0.1/)"; then
    echo "Local HTTPS OK (HTTP $code)"
else
    echo "Local HTTPS check failed. Inspect logs with: docker compose logs nginx" >&2
    exit 1
fi

# ---------------------------------------------------------------
# 7. Confirm the host is listening on 80 and 443 on all interfaces.
#    If either is missing, the router forward cannot succeed.
# ---------------------------------------------------------------
for port in 80 443; do
    if ss -tln | grep -qE "[:.]${port}[[:space:]]"; then
        echo "Listening on TCP $port: OK"
    else
        echo "Warning: nothing is listening on TCP $port" >&2
    fi
done

# ---------------------------------------------------------------
# 8. Detect the LAN address that the router must forward to,
#    and the gateway whose admin page you'll use.
#    'ip route get' reports the source address used to reach the internet.
# ---------------------------------------------------------------
LAN_IP="$(ip -4 route get 1.1.1.1 | awk '{for (i = 1; i <= NF; i++) if ($i == "src") print $(i + 1)}')"
GATEWAY="$(ip -4 route show default | awk '{print $3; exit}')"

# ---------------------------------------------------------------
# 9. Print the router checklist. The router can't be configured
#    from this script, so these are the values to enter by hand.
# ---------------------------------------------------------------
cat <<EOF

================ ROUTER CHECKLIST ================
1. Open the router admin page: http://$GATEWAY/
   (Log in with the admin account, not the Wi-Fi password.)

2. Reserve the LAN address for this host (DHCP reservation):
     Host LAN IP : $LAN_IP
     Match it to this machine's MAC address.

3. Create port-forward rules (names vary by brand, often
   "Virtual Server", "NAT", or "Port Forwarding"):
     Rule 1: WAN TCP 443  ->  $LAN_IP:443
     Rule 2: WAN TCP 80   ->  $LAN_IP:80

4. Keep the public IP in mind. If it changes, rerun this
   script to regenerate the certificate.

5. Test from mobile data, not from home Wi-Fi (many routers
   don't support hairpin NAT):
     https://$PUBLIC_IP/
   Expect a certificate warning. Accepting it is normal here.
==================================================
EOF
