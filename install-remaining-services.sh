#!/usr/bin/env bash
# Install the supported UDP routing foundation.
# Protocol installers provide their own complete authenticated configurations.
set -euo pipefail

state_dir="${V6_STATE_DIR:-/etc/frimps-v6}"
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
die() { echo "v6 remaining services: $*" >&2; exit 1; }
[[ "${EUID}" -eq 0 ]] || die 'run as root'
command -v systemctl >/dev/null 2>&1 || die 'systemd is required'
install -d -m 700 "$state_dir" /etc/frimps-v6

# The routing service is intentionally installed before consumers. All direct
# ports RETURN from its chain; range services are routed only after exceptions.
install -m 700 "$script_dir/udp-routing.sh" /usr/local/libexec/frimps-v6-udp-routing
cat > /etc/systemd/system/frimps-v6-udp-routing.service <<'EOF'
[Unit]
Description=Frimps v6 ordered UDP ingress policy
After=network-online.target
Wants=network-online.target
Before=hysteria1-server.service frimps-slowdns.service

[Service]
Type=oneshot
ExecStart=/usr/local/libexec/frimps-v6-udp-routing apply
ExecStop=/usr/local/libexec/frimps-v6-udp-routing remove
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
echo 'Hysteria 1 UDP routing staged.'
