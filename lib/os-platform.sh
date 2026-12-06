#!/usr/bin/env bash
# Shared preflight and official package setup for supported server releases.
eng_detect_platform() {
 local ID= VERSION_ID= PRETTY_NAME= version tool
 [[ -r /etc/os-release ]] || { echo 'Cannot identify this operating system.' >&2; return 1; }
 source /etc/os-release
 case "$ID:$VERSION_ID" in
  debian:12|debian:13|ubuntu:22.04|ubuntu:24.04) ;;
  *) echo 'Use Debian 12/13 or Ubuntu 22.04/24.04 LTS.' >&2; return 1 ;;
 esac
 for tool in apt-get dpkg systemctl; do
  command -v "$tool" >/dev/null 2>&1 || { echo "Required system tool missing: $tool" >&2; return 1; }
 done
 [[ $(dpkg --print-architecture) == amd64 ]] || { echo 'An amd64 VPS is required.' >&2; return 1; }
 [[ -d /run/systemd/system ]] || { echo 'A booted systemd VPS is required.' >&2; return 1; }
 version=$(systemctl --version)
 [[ $version =~ ^systemd\ ([0-9]+) ]] && ((BASH_REMATCH[1] >= 249)) || { echo 'systemd 249 or newer is required.' >&2; return 1; }
 ENG_OS_ID=$ID
 ENG_OS_VERSION=$VERSION_ID
 printf 'NewDevs platform: %s (amd64)\n' "${PRETTY_NAME:-$ID $VERSION_ID}"
}

eng_install_dependencies() {
 # List pending automatic restarts; managed VPN services are started explicitly.
 export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
 apt-get update || return
 if [[ $ENG_OS_ID == ubuntu ]]; then
  apt-get install -y --no-install-recommends software-properties-common || return
  add-apt-repository --yes --no-update universe || return
  apt-get update || return
 fi
 apt-get install -y --no-install-recommends ca-certificates curl git jq openssl unzip tar \
  nftables iproute2 cron logrotate nginx haproxy dropbear-bin openssh-server python3 \
  certbot python3-venv python3-cryptography cmake build-essential dnsutils util-linux procps passwd tzdata || return
 bash "${dir:?Installer directory is required}/install-certbot.sh" || return
 if [[ $ENG_OS_ID == ubuntu && $ENG_OS_VERSION == 22.04 ]]; then
  bash "${dir:?Installer directory is required}/install-nginx-ubuntu.sh" || return
 fi
 python3 - <<'PY'
import hashlib, sqlite3, ssl, sys
if sys.version_info < (3, 10):
    raise SystemExit('Python 3.10 or newer is required')
if not hasattr(hashlib, 'scrypt'):
    raise SystemExit('Python OpenSSL scrypt support is required for panel passwords')
ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
with sqlite3.connect(':memory:') as database:
    database.execute('SELECT 1')
PY
}
