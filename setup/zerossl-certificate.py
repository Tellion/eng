#!/usr/bin/env python3
"""ZeroSSL registration and issuance using the existing certificate paths."""
import argparse
import configparser
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import urllib.error
import urllib.parse
import urllib.request

SERVER = 'https://acme.zerossl.com/v2/DV90'
EAB_ENDPOINT = 'https://api.zerossl.com/acme/eab-credentials-email'
STATE = Path('/etc/frimps-v6')
CERTBOT = '/opt/newdevs-certbot/bin/certbot'


def valid_email(value):
    return bool(re.fullmatch(r'[^\s@=]+@[^\s@=]+\.[^\s@=]+', value))


def credentials(email, path):
    if path.is_symlink():
        raise ValueError('ZeroSSL credential file must not be a symlink')
    if path.exists():
        os.chmod(path, 0o600)
        data = json.loads(path.read_text(encoding='utf-8'))
        if email and email != data.get('email'):
            raise ValueError('ZeroSSL is already registered with a different email; preserve the existing account')
    else:
        email = email or input('ZeroSSL account email: ').strip()
        if not valid_email(email):
            raise ValueError('A valid ZeroSSL account email is required')
        request = urllib.request.Request(
            EAB_ENDPOINT, data=urllib.parse.urlencode({'email': email}).encode(),
            headers={'User-Agent': 'NewDevs-ACME/1.0'})
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                data = json.load(response)
        except (urllib.error.URLError, ValueError) as error:
            raise ValueError('ZeroSSL account registration failed; retry later or check your ZeroSSL account') from error
        data = {key: data.get(key) for key in ('eab_kid', 'eab_hmac_key')}
        data['email'] = email
        validate_credentials(data)
        fd, temporary = tempfile.mkstemp(prefix='.zerossl-', dir=path.parent)
        try:
            with os.fdopen(fd, 'w', encoding='utf-8') as stream:
                json.dump(data, stream)
                stream.write('\n')
            os.replace(temporary, path)
        finally:
            if os.path.exists(temporary):
                os.unlink(temporary)
    validate_credentials(data)
    return data


def validate_credentials(data):
    if not valid_email(data.get('email', '')):
        raise ValueError('Invalid saved ZeroSSL email')
    for key in ('eab_kid', 'eab_hmac_key'):
        if not isinstance(data.get(key), str) or not re.fullmatch(r'[A-Za-z0-9_=-]+', data[key]):
            raise ValueError('ZeroSSL did not return valid EAB credentials; check registration before retrying')


def needs_migration(renewal):
    if not renewal.exists():
        return False
    config = configparser.ConfigParser(interpolation=None)
    config.read_string('[certificate]\n' + renewal.read_text(encoding='utf-8'))
    return config.get('renewalparams', 'server', fallback='').rstrip('/') != SERVER.rstrip('/')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('domain')
    args = parser.parse_args()
    if os.geteuid() != 0:
        raise SystemExit('Run as root')
    if not re.fullmatch(r'[A-Za-z0-9](?:[A-Za-z0-9.-]*[A-Za-z0-9])?', args.domain):
        raise SystemExit('Invalid server domain')
    if STATE.is_symlink():
        raise SystemExit('Certificate state directory must not be a symlink')
    STATE.mkdir(mode=0o700, parents=True, exist_ok=True)
    import fcntl
    with (STATE / 'zerossl.lock').open('w') as lock:
        os.chmod(lock.name, 0o600)
        fcntl.flock(lock, fcntl.LOCK_EX)
        data = credentials(os.environ.get('V6_ZEROSSL_EMAIL', '').strip(), STATE / 'zerossl-account.json')
        fd, config_path = tempfile.mkstemp(prefix='.zerossl-', suffix='.ini', dir=STATE)
        try:
            with os.fdopen(fd, 'w', encoding='utf-8') as config:
                config.write(f'server = {SERVER}\nemail = {data["email"]}\n')
                config.write(f'eab-kid = {data["eab_kid"]}\neab-hmac-key = {data["eab_hmac_key"]}\n')
            command = [CERTBOT, 'certonly', '--config', config_path, '--non-interactive',
                       '--agree-tos', '--webroot', '-w', '/var/www/eng-acme',
                       '--cert-name', args.domain, '-d', args.domain]
            if needs_migration(Path('/etc/letsencrypt/renewal') / (args.domain + '.conf')):
                command.append('--force-renewal')
            subprocess.run(command, check=True)
        finally:
            os.unlink(config_path)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        raise SystemExit(f'ZeroSSL certificate setup failed: {error}') from None
