#!/usr/bin/env bash
# Observe health; systemd owns crash recovery. No repeated protocol restarts.
set -uo pipefail
source "$(dirname "$0")/supported-services.sh"
failed=0
for unit in $ENG_SERVICE_UNITS; do
  systemctl cat "$unit" >/dev/null 2>&1 || continue
  if ! timeout 5 systemctl is-active --quiet "$unit"; then echo "Unhealthy: $unit"; failed=1; fi
done
exit "$failed"
