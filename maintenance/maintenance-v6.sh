#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -eq 0 ]] || exit 1
dir="$(cd -- "$(dirname "$0")" && pwd)"
state="${V6_STATE_DIR:-/etc/frimps-v6}"
source "$dir/supported-services.sh"
case "${1:-}" in
 cleanup)
  bash "$dir/ssh-accounts.sh" cleanup
  if [[ -s "$state/xray-settings.json" ]]; then bash "$dir/xray-accounts.sh" cleanup; fi
  if [[ -s "$state/hysteria1-users.json" ]]; then
    while IFS= read -r name; do V6_DELETE_EXPIRED_ONLY=1 bash "$dir/hysteria1-accounts.sh" delete "$name"; done < <(jq -r --arg today "$(date -u +%F)" '.[]|select(.expiresAt < $today)|.name' "$state/hysteria1-users.json")
  fi ;;
 monitor) ss -Hntup ;;
 restart)
  case "${2:-}" in
   ssh) units='frimps-v6-dropbear frimps-v6-sshws frimps-v6-payloadgate frimps-v6-tlsmux nginx haproxy';;
   udp) units='hysteria1-server';; slowdns) units='frimps-slowdns';; xray) units='frimps-xray';; all) units="$ENG_SERVICE_UNITS";; *) echo 'Select ssh, udp, slowdns, xray or all' >&2; exit 1;;
  esac
  for unit in $units; do [[ $unit != ssh ]] || continue; systemctl try-restart "$unit"; done ;;
 logs) journalctl --no-pager -n 120 -u frimps-v6-payloadgate -u frimps-v6-tlsmux -u hysteria1-server -u frimps-slowdns -u frimps-xray ;;
 *) echo 'Usage: maintenance-v6.sh {cleanup|monitor|restart FAMILY|logs}' >&2; exit 1;;
esac
