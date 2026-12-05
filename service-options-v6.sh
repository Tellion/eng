#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -eq 0 ]] || exit 1
state="${V6_STATE_DIR:-/etc/frimps-v6}"
[[ -f "$state/service-options.env" ]] || { echo 'Install ENG first' >&2; exit 1; }
source "$state/service-options.env"
echo "SlowDNS: $V6_SLOWDNS_NS"
echo 'Use hysteria1-accounts.sh speed UP DOWN to set the Hysteria server ceilings.'
echo 'Domain/NS identity changes require a reviewed certificate and DNS migration.'
