#!/usr/bin/env python3
"""Enforce password-only authentication for managed VPN users, never administrators."""
import argparse
import base64
import contextlib
import datetime as dt
import fcntl
import json
import os
from pathlib import Path
import pwd
import re
import stat
import subprocess
import tempfile

POLICY = Path('/etc/ssh/frimps-app-policy.conf')
ADMIN = Path('/etc/ssh/sshd_config')
BACKUPS = Path('/var/backups/frimps-v6/password-policy')
MARKER = '# NewDevs password account policy include'
OLD_MARKER = '# ENG app certificate policy include'
HEADER = '# NewDevs password-only VPN accounts'


def run(*args, check=True):
    return subprocess.run(list(map(str, args)), capture_output=True, text=True,
                          check=check, timeout=30)


def atomic(path, data, mode=0o600):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(dir=path.parent, prefix='.' + path.name + '-')
    try:
        with os.fdopen(fd, 'wb') as stream:
            stream.write(data)
        os.chmod(temporary, mode)
        os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def append_include(text, policy):
    for marker in (MARKER, OLD_MARKER):
        if marker in text:
            prefix, suffix = text.rsplit(marker, 1)
            if suffix.strip() != 'Match all\nInclude ' + str(policy):
                raise ValueError('Managed SSH include was modified; refusing to replace it')
            text = prefix
    return text.rstrip() + '\n\n' + MARKER + '\nMatch all\nInclude ' + str(policy) + '\n'


def render(names):
    if not names:
        return HEADER + '\n'
    return (HEADER + '\nMatch all\nMatch User ' + ','.join(sorted(names)) + '\n'
            '    AuthenticationMethods password\n    PasswordAuthentication yes\n'
            '    KbdInteractiveAuthentication no\n    PubkeyAuthentication no\n'
            '    AuthorizedKeysFile none\nMatch all\n')


def effective(config, name):
    text = run('/usr/sbin/sshd', '-T', '-f', config, '-C',
               f'user={name},host=localhost,addr=127.0.0.1').stdout
    return dict(line.split(' ', 1) for line in text.splitlines() if ' ' in line)


def apply(state, admin=ADMIN, policy=POLICY, backups=BACKUPS):
    store = state / 'ssh-users.json'
    rows = json.loads(store.read_text()) if store.exists() else []
    if not isinstance(rows, list):
        raise ValueError('Invalid managed SSH account store')
    names = set()
    for row in rows:
        if not isinstance(row, dict) or not isinstance(row.get('name'), str) or not re.fullmatch(r'[a-z0-9_][a-z0-9_-]{0,31}', row['name']):
            raise ValueError('Invalid managed VPN username')
        dt.date.fromisoformat(row['expiresAt'])
        if row['name'] == 'root':
            raise ValueError('Administrative accounts cannot be VPN users')
        try:
            account = pwd.getpwnam(row['name'])
        except KeyError:
            continue
        if account.pw_uid < 1000 or account.pw_uid == 65534:
            raise ValueError('System accounts cannot be VPN users')
        names.add(row['name'])
    configs = [admin]
    backend = state / 'sshd-backend.conf'
    if backend.exists():
        configs.append(backend)
    for path in [*configs, policy, store]:
        if path.is_symlink():
            raise ValueError('Refusing symlink in managed SSH policy paths')
        if path.exists() and (not stat.S_ISREG(path.stat().st_mode) or path.stat().st_uid != 0):
            raise ValueError('SSH configuration and account store must be root-owned files')
    if policy.exists() and not policy.read_text().startswith((HEADER, '# ENG app account policy')):
        raise ValueError('Unmanaged SSH policy file; no changes applied')
    before_root = {str(p): effective(p, 'root') for p in configs}
    updates = {p: append_include(p.read_text(), policy).encode() for p in configs}
    updates[policy] = render(names).encode()
    if store.exists():
        updates[store] = (json.dumps([dict(row, accountType='password') for row in rows], indent=2) + '\n').encode()
    saved = {str(p): {'data': base64.b64encode(p.read_bytes()).decode(), 'mode': stat.S_IMODE(p.stat().st_mode)} if p.exists() else None for p in updates}
    if all(p.exists() and p.read_bytes() == data for p, data in updates.items()):
        for config in configs:
            run('/usr/sbin/sshd', '-t', '-f', config)
            for name in names:
                settings = effective(config, name)
                if settings.get('authenticationmethods') != 'password' or settings.get('pubkeyauthentication') != 'no' or settings.get('passwordauthentication') != 'yes':
                    raise ValueError('Custom SSH rules override password-only VPN authentication')
        print('Managed VPN accounts already use password-only SSH.')
        return
    backups.mkdir(parents=True, exist_ok=True, mode=0o700)
    backup = Path(tempfile.mkdtemp(prefix='password-policy-', dir=backups))
    atomic(backup / 'files.json', json.dumps(saved, indent=2).encode())
    services = ['ssh.service'] + (['frimps-v6-ssh-backend.service'] if backend.exists() else [])
    active = [s for s in services if run('systemctl', 'is-active', '--quiet', s, check=False).returncode == 0]
    def reload():
        for service in active:
            run('systemctl', 'kill', '--kill-who=main', '--signal=HUP', service)
    try:
        for path, data in updates.items():
            atomic(path, data, saved[str(path)]['mode'] if saved[str(path)] else 0o600)
        for config in configs:
            run('/usr/sbin/sshd', '-t', '-f', config)
            root = effective(config, 'root')
            for key in ('passwordauthentication', 'pubkeyauthentication', 'authenticationmethods', 'authorizedkeysfile'):
                if root.get(key) != before_root[str(config)].get(key):
                    raise ValueError('Administrative SSH authentication changed; rolling back')
            for name in names:
                settings = effective(config, name)
                expected = dict(passwordauthentication='yes', pubkeyauthentication='no', authenticationmethods='password', kbdinteractiveauthentication='no', authorizedkeysfile='none')
                if any(settings.get(k) != v for k, v in expected.items()):
                    raise ValueError('Custom SSH rules override password-only VPN authentication')
        reload()
    except BaseException:
        for path, item in saved.items():
            if item is None:
                Path(path).unlink(missing_ok=True)
            else:
                atomic(Path(path), base64.b64decode(item['data']), item['mode'])
        with contextlib.suppress(subprocess.SubprocessError):
            reload()
        raise
    print(f'Password-only SSH applied to {len(names)} VPN accounts. Backup: {backup}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--state-dir', type=Path, default=Path('/etc/frimps-v6'))
    parser.add_argument('--account-lock-held', action='store_true')
    args = parser.parse_args()
    if os.geteuid() != 0:
        parser.error('Run as root')
    args.state_dir.mkdir(parents=True, exist_ok=True, mode=0o700)
    lock = args.state_dir / '.ssh-accounts.lock'
    if args.account_lock_held:
        if (os.fstat(9).st_dev, os.fstat(9).st_ino) != (lock.stat().st_dev, lock.stat().st_ino):
            raise ValueError('Expected inherited managed-account lock')
        apply(args.state_dir)
    else:
        with lock.open('a') as stream:
            fcntl.flock(stream, fcntl.LOCK_EX)
            apply(args.state_dir)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, KeyError, subprocess.SubprocessError) as error:
        raise SystemExit('NewDevs password policy: ' + str(error))
