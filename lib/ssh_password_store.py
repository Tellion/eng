#!/usr/bin/env python3
"""Root-only reversible storage for passwords chosen through the account manager."""
import argparse
import hmac
import json
import os
from pathlib import Path
import re
import stat
import sys
from cryptography.fernet import Fernet, InvalidToken


def shadow_hash(name):
    if not re.fullmatch(r'[a-z0-9_][a-z0-9_-]{0,31}', name):
        raise ValueError('Invalid SSH account name')
    for line in Path('/etc/shadow').read_text().splitlines():
        fields = line.split(':')
        if fields[0] == name:
            return fields[1]
    raise ValueError('Managed SSH account is missing')


def cipher(state, create=False):
    path = state / 'ssh-password.key'
    if create:
        try:
            fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        except FileExistsError:
            pass
        else:
            with os.fdopen(fd, 'wb') as stream:
                stream.write(Fernet.generate_key())
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_uid != 0 or stat.S_IMODE(info.st_mode) != 0o600:
        raise ValueError('SSH password key must be a root-owned regular file with mode 0600')
    return Fernet(path.read_bytes())


def seal(state, name, password):
    if not password or len(password) > 128 or any(ord(c) < 32 or ord(c) == 127 for c in password):
        raise ValueError('Use a password of 1-128 characters without control characters')
    data = dict(name=name, password=password, shadowHash=shadow_hash(name))
    return cipher(state, create=True).encrypt(json.dumps(data).encode()).decode()


def reveal(state, user):
    token = user.get('passwordCiphertext')
    if not token:
        return 'Not saved for this existing account; set its password once with Edit / Change password.'
    try:
        data = json.loads(cipher(state).decrypt(token.encode()))
        if data['name'] != user['name'] or not hmac.compare_digest(data['shadowHash'], shadow_hash(user['name'])):
            return 'Changed outside the account manager; set its password again to enable viewing.'
        return data['password']
    except (OSError, ValueError, KeyError, InvalidToken, TypeError):
        return 'Saved password unavailable; restore the matching SSH password key or set the password again.'


def main():
    if os.geteuid() != 0:
        raise SystemExit('Run as root')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['seal', 'hash'])
    parser.add_argument('name')
    args = parser.parse_args()
    state = Path(os.environ.get('V6_STATE_DIR', '/etc/frimps-v6'))
    if args.action == 'hash':
        print(shadow_hash(args.name))
    else:
        print(seal(state, args.name, sys.stdin.read(1024).removesuffix('\n')))


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError) as error:
        raise SystemExit(str(error)) from None
