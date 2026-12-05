#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/supported-services.sh"
for unit in $ENG_SERVICE_UNITS; do
 case "$unit" in frimps-*|hysteria1-server)
  systemctl cat "$unit" >/dev/null 2>&1 || continue
  install -d -m 755 "/etc/systemd/system/$unit.service.d"
  printf '[Service]\nRestartSec=3\nLimitNOFILE=65536\nLogRateLimitIntervalSec=30s\nLogRateLimitBurst=1000\n' >"/etc/systemd/system/$unit.service.d/70-eng-limits.conf";;
 esac
done
systemctl daemon-reload
