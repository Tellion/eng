#!/usr/bin/env bash
# Jammy's nginx 1.18 truncates some modern gRPC streams. Use signed stable nginx.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run as root' >&2; exit 1; }
source /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 22.04 ]] || { echo 'This nginx setup is for Ubuntu 22.04 only.' >&2; exit 1; }
[[ ! -L /usr/sbin/policy-rc.d ]] || { echo 'Review the existing policy-rc.d symlink before package setup.' >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
apt-get install -y --no-install-recommends curl ca-certificates gnupg ubuntu-keyring
temp=$(mktemp -d)
backup="/var/backups/frimps-v6/nginx-ubuntu-$(date -u +%Y%m%dT%H%M%SZ)-$$"
install -d -m 700 "$backup"
[[ ! -d /etc/nginx ]] || cp -a /etc/nginx "$backup/nginx"
cleanup() {
 if [[ -f "$temp/policy-installed" ]]; then
  if [[ -e "$backup/policy-rc.d" ]]; then cp -a "$backup/policy-rc.d" /usr/sbin/policy-rc.d; else rm -f /usr/sbin/policy-rc.d; fi
 fi
 rm -rf -- "$temp"
}
trap cleanup EXIT
curl -fsSL --retry 3 https://nginx.org/keys/nginx_signing.key -o "$temp/key.asc"
gpg --batch --show-keys --with-colons "$temp/key.asc" >"$temp/keys"
mapfile -t fingerprints < <(awk -F: '$1=="pub"{primary=1;next} primary && $1=="fpr"{print $10;primary=0}' "$temp/keys")
[[ ${#fingerprints[@]} -gt 0 ]] || { echo 'No nginx signing keys found.' >&2; exit 1; }
for fingerprint in "${fingerprints[@]}"; do
 case "$fingerprint" in
  8540A6F18833A80E9C1653A42FD21310B49F6B46|573BFD6B3D8FBC641079A6ABABF5BD827BD9BF62|9E9BE90EACBCDE69FE9B204CBCDCD8A38D88A2B3) ;;
  *) echo 'Unexpected nginx signing key; no repository trusted.' >&2; exit 1 ;;
 esac
done
gpg --batch --dearmor --output "$temp/key.gpg" "$temp/key.asc"
install -m 644 "$temp/key.gpg" /usr/share/keyrings/newdevs-nginx.gpg
printf '%s\n' 'deb [signed-by=/usr/share/keyrings/newdevs-nginx.gpg] https://nginx.org/packages/ubuntu jammy nginx' >/etc/apt/sources.list.d/newdevs-nginx.list
printf 'Package: nginx*\nPin: origin nginx.org\nPin-Priority: 900\n' >/etc/apt/preferences.d/newdevs-nginx
chmod 644 /etc/apt/sources.list.d/newdevs-nginx.list /etc/apt/preferences.d/newdevs-nginx
apt-get update
# Keep package scripts from starting the packaged port-80 welcome site while
# HAProxy owns public ports. Restore any administrator policy on every exit.
[[ ! -e /usr/sbin/policy-rc.d ]] || cp -a /usr/sbin/policy-rc.d "$backup/policy-rc.d"
touch "$temp/policy-installed"
printf '#!/bin/sh\n# Temporary NewDevs nginx package setup\nexit 101\n' >/usr/sbin/policy-rc.d
chmod 755 /usr/sbin/policy-rc.d
apt-get -o Dpkg::Options::=--force-confnew install -y nginx
# Both distro and upstream packages load conf.d. Retain the distro-style
# sites-enabled directory used by the installer's temporary ACME welcome site.
install -d -m 755 /etc/nginx/sites-available /etc/nginx/sites-enabled
if [[ -f /etc/nginx/conf.d/default.conf ]]; then
 mv /etc/nginx/conf.d/default.conf "$backup/default-from-package.conf"
fi
python3 - <<'PY'
from pathlib import Path
import re
p = Path('/etc/nginx/nginx.conf')
text = p.read_text()
if not re.search(r'include\s+/etc/nginx/sites-enabled/\*;', text):
    pattern = r'(include\s+/etc/nginx/conf\.d/\*\.conf;)'
    text, count = re.subn(pattern, r'\1\n    include /etc/nginx/sites-enabled/*;', text)
    if count != 1:
        raise SystemExit('Unrecognized nginx configuration; inspect the saved backup')
    p.write_text(text)
PY
nginx -t
systemctl daemon-reload
systemctl enable nginx
systemctl restart nginx
systemctl is-active --quiet nginx
nginx -v
printf 'Ubuntu nginx gRPC compatibility configured. Backup: %s\n' "$backup"
