#!/usr/bin/env bash
# Public entry point: prepare grouped sources for the existing runtime installer.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run as root' >&2; exit 1; }
source_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
for tool in tar mktemp cp find chmod; do
 command -v "$tool" >/dev/null 2>&1 || { echo "Install $tool first." >&2; exit 1; }
done
stage=$(mktemp -d "${TMPDIR:-/tmp}/newdevs-install.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
if [[ ! -f "$source_dir/setup/install-frimps.sh" ]]; then
 command -v curl >/dev/null 2>&1 || { echo 'Install curl first.' >&2; exit 1; }
 mkdir "$stage/source"
 curl --fail --silent --show-error --location --retry 3 \
  --output "$stage/source.tar.gz" https://codeload.github.com/Tellion/eng/tar.gz/refs/heads/main
 tar --extract --gzip --file "$stage/source.tar.gz" --directory "$stage/source" \
  --strip-components=1 --no-same-owner --no-same-permissions
 source_dir="$stage/source"
fi
[[ -f "$source_dir/setup/install-frimps.sh" && -f "$source_dir/setup/install-v6.sh" ]] || { echo 'Incomplete NewDevs source download.' >&2; exit 1; }
mkdir "$stage/runtime"
for group in setup menu lib maintenance config panel protocols/ssh protocols/slowdns protocols/hysteria protocols/xray; do
 [[ -d "$source_dir/$group" ]] || { echo "Missing source folder: $group" >&2; exit 1; }
 while IFS= read -r -d '' file; do
  target="$stage/runtime/${file##*/}"
  [[ ! -e "$target" ]] || { echo "Duplicate runtime filename: ${file##*/}" >&2; exit 1; }
  cp -- "$file" "$target"
 done < <(find "$source_dir/$group" -maxdepth 1 -type f -print0)
done
for name in dnstt-source payloadgate sshws tlsmux; do
 [[ -d "$source_dir/gateways/$name" ]] || { echo "Missing gateway source: $name" >&2; exit 1; }
 cp -a -- "$source_dir/gateways/$name" "$stage/runtime/$name"
done
find "$stage/runtime" -maxdepth 1 -type f -name '*.sh' -exec chmod 755 {} +
bash "$stage/runtime/install-frimps.sh" "$@"
