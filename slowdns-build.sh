#!/usr/bin/env bash
# Build the production DNSTT engine without replacing the system Go compiler.
set -euo pipefail
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
[[ $EUID -eq 0 ]] || { echo 'run as root' >&2; exit 1; }
case "$(uname -m)" in x86_64|amd64) ;; *) echo 'The default installer supports Linux amd64.' >&2; exit 1;; esac
bash "$script_dir/install-go-toolchain.sh"
go_root=/opt/frimps-go-1.27.4
build=/var/cache/frimps-dnstt/upstream-20260501
python3 "$script_dir/dnstt-build.py" --implementation upstream-20260501 \
  --go "$go_root/bin/go" --target linux-amd64 --output "$build"
