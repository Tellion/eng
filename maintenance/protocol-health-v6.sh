#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/supported-services.sh"
systemctl --no-pager --full status $ENG_SERVICE_UNITS || true
if systemctl is-active --quiet frimps-slowdns; then
 timeout 45 bash "$(dirname "$0")/slowdns-audit.sh" --local
fi
ss -lntup
