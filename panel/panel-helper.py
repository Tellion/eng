#!/usr/bin/env python3
"""Root-only, bounded Unix-socket bridge to ENG's existing account tools."""
import json
import os
from pathlib import Path
import re
import secrets
import socket
import struct
import subprocess

ROOT = Path('/usr/local/lib/frimps-v6')
SOCKET = '/run/frimps-panel/control.sock'
STATE = Path('/etc/frimps-v6')
LIMIT = 65536
PROTOCOLS = ('ssh', 'hysteria1', 'vless', 'vmess', 'trojan', 'shadowsocks', 'combined')
XRAY = PROTOCOLS[-5:]
SERVICES = ('ssh', 'nginx', 'haproxy', 'frimps-v6-sshws', 'frimps-v6-payloadgate',
            'frimps-v6-tlsmux', 'frimps-slowdns', 'hysteria1-server', 'frimps-badvpn', 'frimps-xray')


def run(argv, stdin=''):
    # Never accept shell text, caller-selected paths or environment variables.
    env = {'PATH': '/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin',
           'HOME': '/root', 'TERM': 'dumb', 'SYSTEMD_PAGER': 'cat', 'PAGER': 'cat',
           'LANG': 'C.UTF-8'}
    routes = STATE / 'routes.json'
    if routes.exists():
        domain = json.loads(routes.read_text())['primaryDomain']
        if not isinstance(domain, str) or not re.fullmatch(r'[A-Za-z0-9.-]+', domain):
            raise ValueError('Invalid saved primary domain')
        env['V6_DOMAIN'] = domain
    result = subprocess.run(argv, input=stdin, text=True, encoding='utf-8',
                            errors='replace', capture_output=True, timeout=120, env=env)
    output = (result.stdout + result.stderr)[:262144]
    if result.returncode:
        raise ValueError(output or 'ENG operation failed')
    return output


def script(name, *args, stdin=''):
    return run(['/bin/bash', str(ROOT / name), *map(str, args)], stdin)


def dispatch(req):
    if not isinstance(req, dict) or set(req) - {'protocol', 'action', 'name', 'days', 'password', 'uuid', 'uuidMode', 'sskey', 'obfs'}:
        raise ValueError('Invalid request fields')
    action = req.get('action')
    if action == 'dashboard':
        if set(req) != {'action'}:
            raise ValueError('Dashboard takes no account arguments')
        from panel_dashboard import overview
        return json.dumps(overview(STATE))
    if action == 'status':
        return run(['/usr/bin/systemctl', 'show', *SERVICES, '--no-pager',
                    '-p', 'Id', '-p', 'LoadState', '-p', 'ActiveState', '-p', 'UnitFileState'])
    protocol = req.get('protocol')
    if protocol not in PROTOCOLS or action not in ('list', 'create', 'edit', 'details', 'renew', 'delete', 'obfs', 'show-obfs'):
        raise ValueError('Unsupported protocol or operation')
    if action in ('obfs', 'show-obfs'):
        if protocol != 'hysteria1':
            raise ValueError('OBFS settings apply only to Hysteria')
        if action == 'show-obfs':
            return script('hysteria1-accounts.sh', 'obfs')
        obfs = req.get('obfs', '')
        if not isinstance(obfs, str) or not 1 <= len(obfs) <= 256 or any(ord(c) < 32 or ord(c) == 127 for c in obfs):
            raise ValueError('Enter an OBFS password of 1-256 characters without control characters')
        return script('hysteria1-accounts.sh', 'obfs', '--password-stdin', stdin=obfs + '\n')
    name = req.get('name', '')
    if protocol == 'hysteria1' and action == 'create' and name == '':
        # This is a management identifier, not an extra Hysteria credential.
        name = 'udp-' + secrets.token_hex(6)
    if action != 'list' and (not isinstance(name, str) or not re.fullmatch(r'[a-z0-9_][a-z0-9_-]{0,31}', name)):
        raise ValueError('Use 1-32 lowercase letters, digits, underscores or hyphens')
    days = req.get('days', 30)
    if action in ('create', 'renew') and (type(days) is not int or not 1 <= days <= 3650):
        raise ValueError('Validity must be 1-3650 days')
    password = req.get('password', '')
    if not isinstance(password, str) or len(password) > 128 or any(ord(c) < 32 or ord(c) == 127 for c in password):
        raise ValueError('Invalid password')
    if protocol in XRAY:
        if action in ('create', 'edit'):
            credentials = {key: req.get(key, '') for key in ('uuid', 'password', 'sskey')}
            if 'uuidMode' in req:
                credentials['uuidMode'] = req['uuidMode']
            return script('xray-accounts.sh', action, protocol, name, days, '--credentials-stdin', stdin=json.dumps(credentials) + '\n')
        return script('xray-accounts.sh', action, protocol, name, days)
    if action == 'details':
        store = STATE / ('ssh-users.json' if protocol == 'ssh' else 'hysteria1-users.json')
        user = next((u for u in json.loads(store.read_text()) if u['name'] == name), None)
        if user is None:
            raise ValueError('Account not found')
        domain = json.loads((STATE / 'routes.json').read_text())['primaryDomain']
        output = f'Protocol: {protocol}\nHost: {domain}\nExpiry (UTC): {user["expiresAt"]}\n'
        if protocol == 'ssh':
            try:
                address = socket.gethostbyname(domain)
            except OSError:
                address = 'Use the hostname above'
            ns = 'Not configured'
            options = STATE / 'service-options.env'
            if options.exists():
                ns = run(['/bin/bash', '-c', 'source "$1"; printf "%s" "${V6_SLOWDNS_NS:-Not configured}"', 'bash', str(options)])
            public_key = Path('/etc/slowdns/server.pub')
            key = public_key.read_text().strip() if public_key.exists() else 'Not installed'
            return (f'Username: {name}\nServer IP: {address}\n' + output +
                    'Password: cannot be recovered from its system hash; use Edit to set a new password.\n'
                    'SSH: 22\nDropbear: 143 (local backend)\nSSL / TLS: 443\nSSL / WebSocket: 443\n'
                    'WebSocket: 80, 8080, 8880, 2082, 2086\nWebSocket path: /\n'
                    f'TLS SNI: {domain}\nSlowDNS: 53/UDP\nSlowDNS NS: {ns}\nSlowDNS public key: {key}\n'
                    'SlowDNS SSH login: same SSH username and password\n\n'
                    f'HTTP payload:\nGET / HTTP/1.1[crlf]Host: {domain}[crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]\n\n'
                    f'Enhanced payload:\nGET / HTTP/1.1[crlf]Host: bug.com[crlf][crlf]PATCH / HTTP/1.1[crlf]Host: {domain}[crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]\n')
        obfs = run(['/bin/bash', '-c', 'source "$1"; printf "%s" "${V6_HYSTERIA1_OBFS:-}"',
                    'bash', str(STATE / 'service-options.env')])
        return output + f'Ports: 20000-50000 UDP\nAuth: {user["password"]}\nOBFS (shared): {obfs}\n'
    if protocol == 'ssh':
        if action in ('create', 'edit') and not password:
            raise ValueError('Enter the SSH account password')
        return script('ssh-accounts.sh', 'password' if action == 'edit' else action, name, days, stdin=password + '\n')
    if action == 'edit':
        if not password:
            raise ValueError('Enter the new Hysteria auth password')
        return script('hysteria1-accounts.sh', 'password', name, stdin=password + '\n')
    if action == 'create':
        if not password:
            raise ValueError('Enter the Hysteria auth password')
        return script('hysteria1-accounts.sh', action, name, days, '--auth-stdin', stdin=password + '\n')
    return script('hysteria1-accounts.sh', action, name, days, stdin='')


def serve():
    import pwd
    import grp
    if os.geteuid() != 0:
        raise SystemExit('Run helper as root')
    uid = pwd.getpwnam('frimps-panel').pw_uid
    gid = grp.getgrnam('frimps-panel').gr_gid
    path = Path(SOCKET)
    path.unlink(missing_ok=True)
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as server:
        server.bind(SOCKET)
        os.chown(SOCKET, 0, gid)
        os.chmod(SOCKET, 0o660)
        server.listen(8)
        while True:
            conn, _ = server.accept()
            with conn:
                conn.settimeout(5)
                peer = struct.unpack('3i', conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))[1]
                if peer != uid:
                    continue
                try:
                    data = bytearray()
                    while b'\n' not in data and len(data) <= LIMIT:
                        chunk = conn.recv(4096)
                        if not chunk:
                            break
                        data.extend(chunk)
                    if len(data) > LIMIT or not data.endswith(b'\n'):
                        raise ValueError('Invalid request size')
                    req = json.loads(data)
                    # Audit metadata only: never log names/passwords or exports.
                    print(json.dumps({'action': str(req.get('action'))[:20],
                                      'protocol': str(req.get('protocol'))[:20]}), flush=True)
                    response = {'ok': True, 'output': dispatch(req)}
                except Exception as exc:
                    response = {'ok': False, 'output': str(exc)[:4096]}
                try:
                    conn.sendall(json.dumps(response).encode() + b'\n')
                except OSError:
                    pass


if __name__ == '__main__':
    serve()
