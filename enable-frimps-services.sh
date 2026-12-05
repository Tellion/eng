#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -eq 0 ]] || exit 1
source "$(dirname "$0")/supported-services.sh"
for unit in $ENG_SERVICE_UNITS $ENG_TIMER_UNITS; do
  systemctl cat "$unit" >/dev/null 2>&1 || continue
  stopped="$unit"; [[ $stopped == *.timer ]] || stopped+=.service
  [[ ! -f ${V6_STATE_DIR:-/etc/frimps-v6}/stopped-services/$stopped ]] || continue
  systemctl enable --now "$unit"
done
