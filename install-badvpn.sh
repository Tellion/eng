#!/usr/bin/env bash
# Build only UDPGW from the final upstream BadVPN release; no unverified binaries.
set -euo pipefail
[[ $EUID -eq 0 ]] || exit 1
command -v cmake >/dev/null
temp=$(mktemp -d); trap 'rm -rf -- "$temp"' EXIT
git clone --quiet --depth 1 --branch 1.999.130 https://github.com/ambrop72/badvpn.git "$temp/source"
[[ $(git -C "$temp/source" rev-parse HEAD) == 752c6b492bc6866e8af8313a6e348d5e0370fe1f ]] || { echo 'BadVPN tag revision mismatch' >&2; exit 1; }
cmake -S "$temp/source" -B "$temp/build" -DBUILD_NOTHING_BY_DEFAULT=1 -DBUILD_UDPGW=1 -DCMAKE_INSTALL_PREFIX=/usr/local
cmake --build "$temp/build" --parallel 2
mapfile -t binaries < <(find "$temp/build" -type f -name badvpn-udpgw -perm /111)
[[ ${#binaries[@]} == 1 ]] || { echo 'Expected one UDPGW executable' >&2; exit 1; }
install -m 755 "${binaries[0]}" /usr/local/bin/badvpn-udpgw.new
if [[ -f /usr/local/bin/badvpn-udpgw ]]; then cp -p /usr/local/bin/badvpn-udpgw /usr/local/bin/badvpn-udpgw.previous; fi
mv -f /usr/local/bin/badvpn-udpgw.new /usr/local/bin/badvpn-udpgw
cat >/etc/systemd/system/frimps-badvpn.service <<'EOF'
[Unit]
Description=SSH UDP forwarding helper (loopback only)
After=network.target
[Service]
ExecStart=/usr/local/bin/badvpn-udpgw --listen-addr 127.0.0.1:7300 --max-clients 250
Restart=on-failure
RestartSec=3
NoNewPrivileges=true
PrivateTmp=true
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl try-restart frimps-badvpn
systemctl enable --now frimps-badvpn
