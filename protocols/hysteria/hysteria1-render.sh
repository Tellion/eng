#!/usr/bin/env bash
set -euo pipefail
state_dir="${V6_STATE_DIR:-/etc/frimps-v6}"
store="$state_dir/hysteria1-users.json"
config=/etc/hysteria1/config.json
[[ -r "$state_dir/runtime.env" ]] && source "$state_dir/runtime.env"
[[ -r "$state_dir/service-options.env" ]] && source "$state_dir/service-options.env"
cert_file="${V6_CERT_FILE:-${V6_STORED_CERT_FILE:-/etc/certificates/main.crt}}"
key_file="${V6_KEY_FILE:-${V6_STORED_KEY_FILE:-/etc/certificates/main.key}}"
[[ -r "$state_dir/hysteria1-speeds.env" ]] && source "$state_dir/hysteria1-speeds.env"
obfs="${V6_HYSTERIA1_OBFS:-}"
# These are server-side, per-client ceilings.  Client URI values remain
# independently configurable and should reflect each client's actual network.
up_mbps="${V6_HYSTERIA1_UP_MBPS:-1000}"
down_mbps="${V6_HYSTERIA1_DOWN_MBPS:-1000}"
[[ $EUID -eq 0 ]] || { echo 'run as root' >&2; exit 1; }
count="$(jq 'length' "$store")"
[[ "$count" == 0 || -n "$obfs" ]] || { echo 'Choose the Hysteria OBFS when creating an account first.' >&2; exit 1; }
previous=$(mktemp /etc/hysteria1/.previous.XXXXXX)
candidate=$(mktemp /etc/hysteria1/.candidate.XXXXXX)
trap 'rm -f -- "$candidate" "$previous"' EXIT
had_config=0
if [[ -f "$config" ]]; then cp -p "$config" "$previous"; had_config=1; fi
V6_RENDER_OBFS="$obfs" jq -n --arg cert "$cert_file" --arg key "$key_file" --argjson up "$up_mbps" --argjson down "$down_mbps" --slurpfile accounts "$store" '{log:{level:"info"},inbounds:(if ($accounts[0]|length)==0 then [] else [{type:"hysteria",tag:"hysteria1-in",listen:"0.0.0.0",listen_port:36712,up_mbps:$up,down_mbps:$down,obfs:env.V6_RENDER_OBFS,users:[$accounts[0][]|{name:.name,auth_str:.password}],tls:{enabled:true,certificate_path:$cert,key_path:$key}}] end),outbounds:[{type:"direct",tag:"direct"}],route:{final:"direct"}}' > "$candidate"
chmod 600 "$candidate"
if ! sing-box check -c "$candidate"; then
  if ((had_config)); then cp -p "$previous" "$config"; fi
  exit 1
fi
mv -f "$candidate" "$config"
systemctl reset-failed hysteria1-server.service
if ! systemctl try-restart hysteria1-server.service; then
  if ((had_config)); then cp -p "$previous" "$config"; fi
  systemctl reset-failed hysteria1-server.service
  systemctl try-restart hysteria1-server.service || true
  exit 1
fi
