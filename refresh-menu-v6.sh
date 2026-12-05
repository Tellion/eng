#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -eq 0 ]] || exit 1
src="$(cd -- "$(dirname "$0")" && pwd)"; dest=/usr/local/lib/frimps-v6
install -d -m 755 "$dest"
for file in "$src"/*.sh "$src"/*.py; do [[ "$file" -ef "$dest/${file##*/}" ]] || install -m 755 "$file" "$dest/"; done
for file in protocol-versions.json retired-entrypoints.json; do
 [[ "$src/$file" -ef "$dest/$file" ]] || install -m 644 "$src/$file" "$dest/"
done
python3 "$dest/password-accounts-policy.py"
python3 "$dest/retire-unsupported-runtime.py" --apply
for dir in tlsmux payloadgate sshws dnstt-source; do
  [[ "$src/$dir" -ef "$dest/$dir" ]] || cp -a "$src/$dir" "$dest/"
done
ln -sfn "$dest/menu-v6.sh" /usr/local/bin/menu
ln -sfn "$dest/menu-v6.sh" /usr/local/bin/newdevs-menu
ln -sfn "$dest/menu-v6.sh" /usr/local/bin/frimps-v6-menu
bash "$dest/install-maintenance-timer.sh"
bash "$dest/install-health-monitor.sh"
bash "$dest/apply-service-hardening.sh"
bash "$dest/enable-frimps-services.sh"
