#!/usr/bin/env python3
"""Check official stable releases and install digest-verified sing-box on Linux."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tarfile
import tempfile
import urllib.request

REPOS = {'xray': 'XTLS/Xray-core', 'sing-box': 'SagerNet/sing-box'}


def fetch(url):
    if not url.startswith('https://'):
        raise ValueError('HTTPS required')
    req = urllib.request.Request(url, headers={'User-Agent': 'ENG-protocol-updater'})
    with urllib.request.urlopen(req, timeout=40) as response:
        return response.read()


def release(protocol):
    data = json.loads(fetch('https://api.github.com/repos/' + REPOS[protocol] + '/releases/latest'))
    if data.get('prerelease') or data.get('draft'):
        raise ValueError('Expected a published stable release')
    return data


def verified_asset(data, name):
    asset = next((a for a in data['assets'] if a['name'] == name), None)
    if not asset or not str(asset.get('digest', '')).startswith('sha256:'):
        raise ValueError('Official SHA256 asset digest unavailable: ' + name)
    content = fetch(asset['browser_download_url'])
    if hashlib.sha256(content).hexdigest() != asset['digest'][7:]:
        raise ValueError('Asset digest mismatch')
    return content


def singbox():
    if os.geteuid() != 0 or platform.machine() not in ('x86_64', 'amd64'):
        raise ValueError('Installation requires Linux amd64 root')
    data = release('sing-box')
    version = data['tag_name'].removeprefix('v')
    name = 'sing-box-' + version + '-linux-amd64.tar.gz'
    content = verified_asset(data, name)
    with tempfile.TemporaryDirectory() as temp:
        archive = Path(temp) / 'release.tar.gz'
        archive.write_bytes(content)
        target = Path(temp) / 'sing-box'
        with tarfile.open(archive) as tar:
            member = tar.getmember('sing-box-' + version + '-linux-amd64/sing-box')
            if not member.isfile():
                raise ValueError('Expected regular binary')
            with tar.extractfile(member) as src, target.open('wb') as dst:
                shutil.copyfileobj(src, dst)
        target.chmod(0o755)
        subprocess.run([str(target), 'version'], check=True)
        config = Path('/etc/hysteria1/config.json')
        if config.exists():
            subprocess.run([str(target), 'check', '-c', str(config)], check=True)
        destination = Path('/usr/local/bin/sing-box')
        previous = destination.with_suffix('.previous')
        if destination.exists():
            shutil.copy2(destination, previous)
        shutil.copy2(target, destination.with_suffix('.new'))
        os.replace(destination.with_suffix('.new'), destination)
        # Restart only an already active instance, and restore on failure.
        if subprocess.run(['systemctl', 'is-active', '--quiet', 'hysteria1-server']).returncode == 0:
            if subprocess.run(['systemctl', 'restart', 'hysteria1-server']).returncode != 0:
                if previous.exists():
                    os.replace(previous, destination)
                    subprocess.run(['systemctl', 'restart', 'hysteria1-server'], check=False)
                raise ValueError('Hysteria restart failed; previous binary restored where available')
        print('Installed verified sing-box ' + data['tag_name'] + ' for Hysteria 1 (not Hysteria 2)')


def main():
    p = argparse.ArgumentParser()
    p.add_argument('action', choices=['check', 'tag', 'install-singbox'])
    p.add_argument('protocol', choices=list(REPOS), nargs='?')
    args = p.parse_args()
    if args.action == 'install-singbox':
        singbox()
    elif args.action == 'tag':
        if not args.protocol:
            p.error('tag requires protocol')
        print(release(args.protocol)['tag_name'])
    else:
        failures = 0
        for protocol in REPOS:
            try:
                r = release(protocol)
                print(protocol + ': latest stable ' + r['tag_name'] + ' · ' + r['html_url'])
            except Exception as e:
                failures += 1
                print(protocol + ': check failed: ' + str(e))
        print('OpenSSH/Dropbear/Nginx/HAProxy: use Debian security updates. DNSTT: pinned source in dnstt-source/pin.json; verify upstream before repinning.')
        if failures:
            raise SystemExit(1)


if __name__ == '__main__':
    main()
