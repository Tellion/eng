#!/usr/bin/env python3
"""Full administrator account details shared by the panel and terminal menus."""
import argparse
import datetime as dt
import json
import os
from pathlib import Path
import re
import socket
import subprocess
from ssh_password_store import reveal


def option(state, key, fallback='Not configured'):
    path = state / 'service-options.env'
    if not path.exists():
        return fallback
    return subprocess.check_output(['/bin/bash', '-c', 'source "$1"; printf "%s" "${!2}"',
                                    'bash', str(path), key], text=True) or fallback


def details(state, protocol, name):
    if not re.fullmatch(r'[a-zA-Z0-9._-]{1,64}', name):
        raise ValueError('Invalid account identifier')
    filename = 'ssh-users.json' if protocol == 'ssh' else 'hysteria1-users.json'
    user = next((u for u in json.loads((state / filename).read_text()) if u['name'] == name), None)
    if user is None:
        raise ValueError('Account not found')
    domain = json.loads((state / 'routes.json').read_text())['primaryDomain']
    try:
        address = socket.gethostbyname(domain)
    except OSError:
        address = domain
    status = 'expired' if user['expiresAt'] < dt.datetime.now(dt.timezone.utc).date().isoformat() else 'active'
    header = f'Host: {domain}\nServer IP: {address}\nExpiry (UTC): {user["expiresAt"]}\nStatus: {status}\n'
    if protocol == 'hysteria1':
        return ('HYSTERIA 1 ACCOUNT DETAILS\n' + header + 'Ports: 20000-50000 UDP\n'
                f'TLS SNI: {domain}\nAuth: {user["password"]}\nDefault OBFS: {option(state, "V6_HYSTERIA1_OBFS")}\n')
    public_key = Path('/etc/slowdns/server.pub')
    key = public_key.read_text().strip() if public_key.exists() else 'Not installed'
    return ('SSH ACCOUNT DETAILS\n' + header + f'Username: {name}\nPassword: {reveal(state, user)}\n'
            'SSH: 22\nDropbear: 143 (local backend)\nSSL / TLS: 443\nSSL / WebSocket: 443\n'
            'WebSocket: 80, 8080, 8880, 2082, 2086\nWebSocket path: /\n'
            f'TLS SNI: {domain}\nSlowDNS: 53/UDP\nSlowDNS NS: {option(state, "V6_SLOWDNS_NS")}\nSlowDNS public key: {key}\n'
            'SlowDNS SSH login: same SSH username and password\n\n'
            f'HTTP payload:\nGET / HTTP/1.1[crlf]Host: {domain}[crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]\n\n'
            f'Enhanced payload:\nGET / HTTP/1.1[crlf]Host: bug.com[crlf][crlf]PATCH / HTTP/1.1[crlf]Host: {domain}[crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]\n')


def main():
    if os.geteuid() != 0:
        raise SystemExit('Run as root')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('protocol', choices=['ssh', 'hysteria1'])
    parser.add_argument('name')
    parser.add_argument('--state-dir', default=os.environ.get('V6_STATE_DIR', '/etc/frimps-v6'))
    args = parser.parse_args()
    print(details(Path(args.state_dir), args.protocol, args.name))


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error)) from None
