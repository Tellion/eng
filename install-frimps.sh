#!/usr/bin/env bash
# NewDevs Debian 12 installer. No unsupported transports or config exports.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run as root' >&2; exit 1; }
dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# A raw/process-substitution launch needs the rest of the runtime source first.
if [[ ! -f "$dir/install-v6.sh" ]]; then
 for tool in curl tar mktemp; do command -v "$tool" >/dev/null 2>&1 || { echo "Install $tool before running the NewDevs installer." >&2; exit 1; }; done
 bootstrap_dir=$(mktemp -d "${TMPDIR:-/tmp}/newdevs-install.XXXXXX")
 trap 'rm -rf -- "$bootstrap_dir"' EXIT
 mkdir "$bootstrap_dir/source"
 curl --fail --silent --show-error --location --retry 3 \
  --output "$bootstrap_dir/source.tar.gz" \
  https://codeload.github.com/Tellion/eng/tar.gz/refs/heads/main
 tar --extract --gzip --file "$bootstrap_dir/source.tar.gz" --directory "$bootstrap_dir/source" \
  --strip-components=1 --no-same-owner --no-same-permissions
 [[ -s "$bootstrap_dir/source/install-frimps.sh" && -s "$bootstrap_dir/source/install-v6.sh" ]] || { echo 'Incomplete NewDevs source download.' >&2; exit 1; }
 find "$bootstrap_dir/source" -maxdepth 1 -type f -name '*.sh' -exec chmod 755 {} +
 bash "$bootstrap_dir/source/install-frimps.sh" "$@"
 exit "$?"
fi
source /etc/os-release
[[ $ID == debian && $VERSION_ID == 12 ]] || { echo 'Debian 12 is required.' >&2; exit 1; }
for unit in frimps-openvpn-udp frimps-openvpn-tcp frimps-openvpn-gateway frimps-openvpn-stunnel frimps-openvpn-bshield frimps-openvpn-nat wg-quick@wg0 frimps-v6-wireguard-nat hysteria2-server zivpn frimps-slipstream frimps-dns-dispatch frimps-bhttp frimps-bhttp2 frimps-bhttp-mux frimps-bhttp-alt.socket frimps-hcr frimps-hcr-tls frimps-udp-custom frimps-socksip frimps-socksip-network; do
 if systemctl is-active --quiet "$unit" || systemctl is-enabled --quiet "$unit" 2>/dev/null; then
  echo "Unsupported legacy service is still active/enabled: $unit. Use a clean VPS or a separately reviewed migration." >&2
  exit 1
 fi
done
export DEBIAN_FRONTEND=noninteractive
domain="${V6_DOMAIN:-}"; ns="${V6_SLOWDNS_NS:-}"
[[ -n "$domain" ]] || read -r -p 'Server domain: ' domain
[[ -n "$ns" ]] || read -r -p 'SlowDNS delegated domain: ' ns
[[ $domain =~ ^[A-Za-z0-9][A-Za-z0-9.-]+[A-Za-z0-9]$ && $ns =~ ^[A-Za-z0-9][A-Za-z0-9.-]+[A-Za-z0-9]$ ]] || { echo 'Invalid hostname' >&2; exit 1; }
export V6_DOMAIN="$domain" V6_SLOWDNS_NS="$ns"
apt-get update
apt-get install -y --no-install-recommends ca-certificates curl git jq openssl unzip tar nftables iproute2 cron logrotate nginx haproxy dropbear-bin openssh-server python3 certbot cmake build-essential dnsutils
install -d -m 700 /etc/frimps-v6
exec 9>/etc/frimps-v6/installer.lock; flock -n 9 || { echo 'Another installation is running' >&2; exit 1; }
if [[ -s /etc/frimps-v6/routes.json ]]; then
 [[ $(jq -r .primaryDomain /etc/frimps-v6/routes.json) == "$domain" ]] || { echo 'Domain migration needs a reviewed certificate/routing migration.' >&2; exit 1; }
fi
if [[ -s /etc/frimps-v6/service-options.env ]]; then
 saved_ns=$(bash -c 'source "$1"; printf "%s" "${V6_SLOWDNS_NS:-}"' bash /etc/frimps-v6/service-options.env)
 [[ $saved_ns == "$ns" ]] || { echo 'SlowDNS domain migration must preserve and review its existing identity.' >&2; exit 1; }
 if [[ -z ${V6_HYSTERIA1_OBFS:-} ]]; then
  export V6_HYSTERIA1_OBFS=$(bash -c 'source "$1"; printf "%s" "${V6_HYSTERIA1_OBFS:-}"' bash /etc/frimps-v6/service-options.env)
 fi
fi
if [[ -z ${V6_HYSTERIA1_OBFS:-} ]]; then
 [[ ${V6_NONINTERACTIVE:-0} != 1 ]] || { echo 'Set V6_HYSTERIA1_OBFS to your chosen Hysteria 1 obfuscation password.' >&2; exit 1; }
 read -r -s -p 'Hysteria 1 obfuscation password (your choice): ' V6_HYSTERIA1_OBFS
 printf '\n'
fi
[[ -n ${V6_HYSTERIA1_OBFS:-} && ${#V6_HYSTERIA1_OBFS} -le 256 && $V6_HYSTERIA1_OBFS != *[$'\r\n']* ]] || { echo 'Choose a nonempty OBFS value of up to 256 characters without line breaks.' >&2; exit 1; }
export V6_HYSTERIA1_OBFS
install -d -m 755 /var/www/eng-acme/.well-known/acme-challenge
cert="/etc/letsencrypt/live/$domain/fullchain.pem"; key="/etc/letsencrypt/live/$domain/privkey.pem"
if [[ ! -s "$cert" || ! -s "$key" ]]; then
 [[ ! -s /etc/frimps-v6/ACTIVE-TEST-VPS.md ]] || { echo 'Certificate missing on configured server; recover certificate first.' >&2; exit 1; }
 # Only the fresh Debian default site is changed, and it is backed up first.
 if [[ -f /etc/nginx/sites-available/default ]]; then cp -an /etc/nginx/sites-available/default /etc/nginx/sites-available/default.eng-backup; fi
 cat >/etc/nginx/sites-available/default <<EOF
server { listen 80 default_server; server_name $domain; root /var/www/eng-acme; location / { try_files \$uri =404; } }
EOF
 ln -sfn /etc/nginx/sites-available/default /etc/nginx/sites-enabled/default
 nginx -t; systemctl restart nginx
 certbot certonly --non-interactive --agree-tos --register-unsafely-without-email --webroot -w /var/www/eng-acme --cert-name "$domain" -d "$domain"
fi
export V6_CERT_FILE="$cert" V6_KEY_FILE="$key"
bash "$dir/install-go-toolchain.sh"
export PATH="/opt/frimps-go-1.27.4/bin:$PATH"
python3 "$dir/protocol-releases.py" install-singbox
bash "$dir/install-v6.sh"
umask 077
obfs="$V6_HYSTERIA1_OBFS"
printf 'V6_SLOWDNS_NS=%q\nV6_HYSTERIA1_OBFS=%q\n' "$ns" "$obfs" >/etc/frimps-v6/service-options.env
bash "$dir/render-backends.sh"
bash "$dir/render-routing.sh"
bash "$dir/validate-v6.sh"
bash "$dir/stage-services.sh"
V6_CONFIRM_TEST_VPS=YES V6_ALLOW_ACTIVE_V6=YES V6_FRESH_INSTALL=YES bash "$dir/activate-test-vps.sh"
if [[ ! -s /etc/frimps-v6/ssh-capacity.env ]]; then
 bash "$dir/apply-ssh-capacity-fix.sh"
else
 systemctl is-active --quiet frimps-v6-ssh-backend.service || systemctl start frimps-v6-ssh-backend.service
fi
bash "$dir/install-remaining-services.sh"
systemctl enable --now frimps-v6-udp-routing
bash "$dir/hysteria1-install.sh"
bash "$dir/slowdns-install.sh"
bash "$dir/install-badvpn.sh"
bash "$dir/xray-install.sh"
bash "$dir/refresh-menu-v6.sh"
source "$dir/supported-services.sh"
for unit in $ENG_SERVICE_UNITS; do
 systemctl is-active --quiet "$unit" && systemctl is-enabled --quiet "$unit" || { echo "services failed to start: $unit" >&2; exit 1; }
done
echo "NewDevs installation complete: $domain; SlowDNS: $ns. Create accounts with menu or the web panel."
if [[ ${V6_NONINTERACTIVE:-0} != 1 ]]; then bash "$dir/offer-panel.sh"; fi
