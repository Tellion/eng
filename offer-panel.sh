#!/usr/bin/env bash
# Optional final step: a declined/failed panel must not undo a working VPN install.
set -euo pipefail
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
answer=''
read -r -p 'Install the standalone web panel on this VPS? [y/N]: ' answer || answer=''
case "$answer" in
  y|Y|yes|YES|Yes)
    printf '\nSetting up the standalone panel. Create its administrator login when prompted.\n'
    options=()
    if [[ -f /etc/frimps-panel/web.json ]]; then
      read -r -p 'Replace the existing panel login with your chosen login? [y/N]: ' reset || reset=''
      case "$reset" in y|Y|yes|YES|Yes) options+=(--reset-password);; esac
    fi
    if bash "$script_dir/panel-install.sh" "${options[@]}"; then
      echo 'Standalone panel setup completed; use the HTTPS link printed above.'
    else
      echo 'Panel setup did not complete. VPN installation remains available.' >&2
      echo 'Retry with: cd /root/eng && bash ./panel-install.sh' >&2
    fi
    ;;
  *) echo 'Web panel setup skipped. You can install it later with: bash ./panel-install.sh' ;;
esac
