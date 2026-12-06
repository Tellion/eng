#!/usr/bin/env bash
# Keep ACME isolated from distribution Python packages; retain the distro timer.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run as root' >&2; exit 1; }
runtime=/opt/newdevs-certbot
version=5.10.0
[[ ! -L "$runtime" ]] || { echo 'Certbot runtime must not be a symlink.' >&2; exit 1; }
if [[ -e /usr/local/bin/certbot && ! -L /usr/local/bin/certbot ]]; then
 echo 'Review the existing /usr/local/bin/certbot before installing NewDevs Certbot.' >&2
 exit 1
fi
if [[ ! -x "$runtime/bin/certbot" ]] || [[ $("$runtime/bin/certbot" --version) != "certbot $version" ]]; then
 python3 -m venv "$runtime"
 "$runtime/bin/python" -m pip install --disable-pip-version-check "certbot==$version"
fi
"$runtime/bin/python" -m pip check
"$runtime/bin/certbot" --version
install -d -m 755 /usr/local/bin /etc/systemd/system/certbot.service.d
ln -sfn "$runtime/bin/certbot" /usr/local/bin/certbot
cat >/etc/systemd/system/certbot.service.d/newdevs.conf <<EOF
[Service]
ExecStart=
ExecStart=$runtime/bin/certbot -q renew --no-random-sleep-on-renew
EOF
systemctl daemon-reload
systemctl enable --now certbot.timer
