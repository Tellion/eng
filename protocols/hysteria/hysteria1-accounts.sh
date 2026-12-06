#!/usr/bin/env bash
set -Eeuo pipefail
state_dir="${V6_STATE_DIR:-/etc/frimps-v6}"
# Serialize the complete read/modify/render transaction, including expiry jobs.
[[ $EUID -eq 0 ]] || { echo 'run as root' >&2; exit 1; }
install -d -m 700 "$state_dir"
exec 9>"$state_dir/.hysteria1-accounts.lock"
flock -w 30 9 || { echo 'Account store is busy; retry shortly.' >&2; exit 1; }

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/ui-v6.sh"
store="$state_dir/hysteria1-users.json"
clients="${V6_HYSTERIA1_CLIENT_DIR:-/etc/hysteria1/clients}"
options="$state_dir/service-options.env"
[[ -r "$state_dir/service-options.env" ]] && source "$state_dir/service-options.env"
die(){ echo "v6 Hysteria 1: $*" >&2; exit 1; }
[[ $EUID -eq 0 ]] || die 'run as root'; command -v jq >/dev/null || die 'install jq'
action="${1:-}"; name="${2:-}"; valid(){ [[ "$1" =~ ^[a-zA-Z0-9._-]{1,64}$ ]]; }; valid_speed(){ [[ "$1" =~ ^[1-9][0-9]{0,5}$ ]]; }; commit(){ local t; t=$(mktemp "$state_dir/.hy1.XXXXXX"); printf '%s\n' "$1" > "$t"; chmod 600 "$t"; mv "$t" "$store"; }
[[ -f "$store" ]] || die 'run hysteria1-install.sh first'; install -d -m 700 "$clients"
if [[ $action == create || $action == obfs || $action == password || $action == renew || $action == delete || $action == speed ]]; then
  snapshot=$(mktemp "$state_dir/.hy1-transaction.XXXXXX")
  speed_snapshot=$(mktemp "$state_dir/.hy1-speed-transaction.XXXXXX")
  options_snapshot=$(mktemp "$state_dir/.hy1-options-transaction.XXXXXX")
  cp -p "$store" "$snapshot"
  had_speeds=0
  if [[ -f "$state_dir/hysteria1-speeds.env" ]]; then cp -p "$state_dir/hysteria1-speeds.env" "$speed_snapshot"; had_speeds=1; fi
  had_options=0
  if [[ -f "$options" ]]; then cp -p "$options" "$options_snapshot"; had_options=1; fi
  trap 'rm -f -- "$snapshot" "$speed_snapshot" "$options_snapshot" "${temp_options:-}"' EXIT
  trap 'status=$?; trap - ERR; cp -p "$snapshot" "$store"; if ((had_speeds)); then cp -p "$speed_snapshot" "$state_dir/hysteria1-speeds.env"; else rm -f "$state_dir/hysteria1-speeds.env"; fi; if ((had_options)); then cp -p "$options_snapshot" "$options"; else rm -f "$options"; fi; bash "$script_dir/hysteria1-render.sh" >/dev/null 2>&1 || true; exit "$status"' ERR
fi
# Expiry selection may have happened before this transaction acquired its lock.
if [[ ${V6_DELETE_EXPIRED_ONLY:-0} == 1 && ${1:-} == delete ]]; then
  jq -e --arg value "${2:-}" --arg today "$(date -u +%F)" '.[] | select(.name == $value and .expiresAt < $today)' "$store" >/dev/null || exit 0
fi
case "$action" in
 details) python3 "$script_dir/account-details.py" hysteria1 "$name" --state-dir "$state_dir" ;;
 obfs)
  case "${2:-}" in
   '') ui_kv 'Default OBFS' "${V6_HYSTERIA1_OBFS:-Not set}"; exit 0 ;;
   --password-stdin) IFS= read -r obfs || die 'OBFS password required' ;;
   --interactive) IFS= read -r -p 'New default OBFS (all clients must use this): ' obfs || die 'OBFS password required' ;;
   *) die 'use obfs [--interactive|--password-stdin]' ;;
  esac
  [[ -n "$obfs" && ${#obfs} -le 256 && ! "$obfs" =~ [[:cntrl:]] ]] || die 'OBFS must be 1-256 characters without control characters'
  if [[ "$obfs" == "${V6_HYSTERIA1_OBFS:-}" ]]; then ui_kv 'Default OBFS' "$obfs"; echo 'Already set; listener unchanged.'; exit 0; fi
  temp_options=$(mktemp "$state_dir/.hy1-options.XXXXXX")
  if [[ -f "$options" ]]; then sed '/^V6_HYSTERIA1_OBFS=/d' "$options" > "$temp_options"; fi
  printf 'V6_HYSTERIA1_OBFS=%q\n' "$obfs" >> "$temp_options"; chmod 600 "$temp_options"; mv -f "$temp_options" "$options"
  bash "$script_dir/hysteria1-render.sh"
  ui_kv 'Default OBFS' "$obfs"
  echo 'Saved for all Hysteria accounts. Update every client to use this OBFS.' ;;
 password)
  jq -e --arg n "$name" '.[]|select(.name==$n)' "$store" >/dev/null || die 'account does not exist'
  IFS= read -r pass || die 'auth password required'
  [[ -n "$pass" && ${#pass} -le 128 && ! "$pass" =~ [[:cntrl:]] ]] || die 'auth must be 1-128 characters without control characters'
  commit "$(V6_ACCOUNT_AUTH="$pass" jq --arg n "$name" 'map(if .name==$n then .password=env.V6_ACCOUNT_AUTH else . end)' "$store")"
  bash "$script_dir/hysteria1-render.sh"
  echo 'Hysteria auth updated. Shared OBFS and expiry were preserved.' ;;
 create)
  V6_DOMAIN="${V6_DOMAIN:-$(jq -r '.primaryDomain // empty' "$state_dir/routes.json")}"; [[ "$V6_DOMAIN" =~ ^[A-Za-z0-9.-]+$ ]] || die 'primary domain is missing; run install-v6.sh first'
  days="${3:-}"; [[ -n "$name" ]] || name="udp-$(date -u +%s)-${RANDOM}"; valid "$name" || die 'invalid account identifier'; [[ "$days" =~ ^[1-9][0-9]{0,3}$ ]] || die 'invalid days'
  jq -e --arg n "$name" '.[]|select(.name==$n)' "$store" >/dev/null && die 'account exists'
  case "${4:-}" in
   --auth-stdin) IFS= read -r pass || die 'auth password required' ;;
   '') IFS= read -r -p 'Hysteria auth password: ' pass || die 'auth password required' ;;
   *) die 'use interactive auth prompt or --auth-stdin' ;;
  esac
  obfs="${V6_HYSTERIA1_OBFS:-}"
  [[ -n "$obfs" ]] || die 'Set the default OBFS in Hysteria settings before creating an account.'
  [[ -n "$pass" && ${#pass} -le 128 && ! "$pass" =~ [[:cntrl:]] ]] || die 'auth must be 1-128 characters without control characters'
  exp=$(date -u -d "+$days days" +%F)
  commit "$(V6_ACCOUNT_AUTH="$pass" jq --arg n "$name" --arg e "$exp" '.+[{name:$n,password:env.V6_ACCOUNT_AUTH,expiresAt:$e}]' "$store")"
  bash "$script_dir/hysteria1-render.sh"; systemctl reset-failed hysteria1-server.service || true; systemctl enable --now hysteria1-server.service
  ui_success_title 'HYSTERIA 1 ACCOUNT CREATED'; ui_kv 'Domain' "$V6_DOMAIN"; ui_kv 'Port Range' '20000-50000 UDP'; ui_kv 'Auth Password' "$pass"; ui_kv 'Default OBFS' "$obfs"; ui_kv 'Expiry Date' "$exp" ;;
 renew) days="${3:-}"; [[ "$days" =~ ^[1-9][0-9]{0,3}$ ]] || die 'invalid days'; jq -e --arg n "$name" '.[]|select(.name==$n)' "$store" >/dev/null || die 'account does not exist'; today=$(date -u +%F); current=$(jq -r --arg n "$name" '.[]|select(.name==$n)|.expiresAt' "$store"); base="$today"; [[ "$current" > "$today" ]] && base="$current"; exp=$(date -u -d "$base +$days days" +%F); commit "$(jq --arg n "$name" --arg e "$exp" 'map(if .name==$n then .expiresAt=$e else . end)' "$store")"; bash "$script_dir/hysteria1-render.sh"; echo "Hysteria 1 account renewed through $exp" ;;
 delete) commit "$(jq --arg n "$name" 'map(select(.name!=$n))' "$store")"; rm -f "$clients/$name.uri"; bash "$script_dir/hysteria1-render.sh" ;;
 list) jq -r '.[]|[.name,.expiresAt]|@tsv' "$store" | ui_table NAME,EXPIRES ;;
 speed) up="${2:-}"; down="${3:-}"; valid_speed "$up" && valid_speed "$down" || die 'speeds must be positive whole Mbps values'; printf 'V6_HYSTERIA1_UP_MBPS=%q\nV6_HYSTERIA1_DOWN_MBPS=%q\n' "$up" "$down" > "$state_dir/hysteria1-speeds.env"; chmod 600 "$state_dir/hysteria1-speeds.env"; bash "$script_dir/hysteria1-render.sh"; echo "Hysteria 1 speeds updated: upload $up Mbps, download $down Mbps" ;;
 *) die 'usage: hysteria1-accounts.sh {obfs [--interactive|--password-stdin]|create NAME DAYS [--auth-stdin]|renew NAME DAYS|delete NAME|list|speed UP_MBPS DOWN_MBPS}' ;;
esac
