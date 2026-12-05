#!/usr/bin/env bash
set -euo pipefail
state_dir="${V6_STATE_DIR:-/etc/frimps-v6}"
for file in routes.json backends.json runtime.env haproxy-443.cfg nginx-main-tls.conf nginx-plain.conf nginx-ssh-only.conf tlsmux.service payloadgate.service; do test -s "$state_dir/$file"; done
jq -e '.protocols == ["ssh","slowdns","hysteria1","xray"] and .udpPriority == ["slowdns","hysteria1"]' "$state_dir/routes.json" >/dev/null
for port in 80 443 8080 8880 2082 2086; do grep -q "bind :$port$" "$state_dir/haproxy-443.cfg"; done
if grep -Ei 'openvpn|bhttp|hcr|cloudfront' "$state_dir/nginx-main-tls.conf" "$state_dir/payloadgate.service"; then echo 'Unsupported gateway route' >&2; exit 1; fi
haproxy -c -f "$state_dir/haproxy-443.cfg"
echo 'Supported-protocol foundation validation passed.'
