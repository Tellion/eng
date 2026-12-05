#!/usr/bin/env bash
# Project-specific, digest-verified compiler; leave the distribution compiler alone.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo 'Run as root' >&2; exit 1; }
[[ $(uname -m) == x86_64 ]] || { echo 'Linux amd64 required' >&2; exit 1; }
go_root=/opt/frimps-go-1.27.4
if [[ ! -x "$go_root/bin/go" ]]; then
  temp="$(mktemp -d /opt/frimps-go-download.XXXXXXXX)"
  trap 'rm -rf -- "$temp"' EXIT
  curl -fL --retry 3 --connect-timeout 20 -o "$temp/go.tar.gz" https://go.dev/dl/go1.27.4.linux-amd64.tar.gz
  printf '%s  %s\n' '7226736c2339719cda28fbf3a54d71aa63bcefe376e98cef00034268dab24840' "$temp/go.tar.gz" | sha256sum -c -
  tar -xzf "$temp/go.tar.gz" -C "$temp"
  [[ ! -e "$go_root" ]] || { echo "Incomplete compiler directory: $go_root; inspect before retrying." >&2; exit 1; }
  mv -- "$temp/go" "$go_root"
fi
