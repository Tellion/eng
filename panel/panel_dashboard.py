"""Read-only panel overview. Never returns account credentials or key material."""
import datetime as dt
import json
import os
from pathlib import Path
import shutil


def overview(state, proc=Path('/proc'), disk='/'):
    accounts, warnings = [], []
    today = dt.datetime.now(dt.timezone.utc).date()

    def load(filename, default):
        path = state / filename
        if not path.exists():
            return default
        if path.stat().st_size > 8 * 1024 * 1024:
            raise ValueError('Account store exceeds dashboard limit')
        return json.loads(path.read_text())

    def rows(protocol, records):
        if not isinstance(records, list):
            raise ValueError('Invalid account store')
        for record in records:
            if not isinstance(record, dict):
                raise ValueError('Invalid account record')
            if protocol == 'ssh' and record.get('accountType', 'password') != 'password':
                continue
            name, expiry = record.get('name'), record.get('expiresAt')
            if not isinstance(name, str) or not isinstance(expiry, str):
                raise ValueError('Invalid account identity or expiry')
            try:
                days = (dt.date.fromisoformat(expiry) - today).days
            except ValueError:
                days = None
            accounts.append({'name': name[:64], 'protocol': protocol, 'expiresAt': expiry[:10],
                             'managementProtocol': 'combined' if record.get('combinedId') else protocol,
                             'daysLeft': days, 'status': 'unknown' if days is None else
                             'expired' if days < 0 else 'expiring' if days <= 3 else 'active'})

    for protocol, filename in [('ssh', 'ssh-users.json'), ('hysteria1', 'hysteria1-users.json')]:
        try:
            rows(protocol, load(filename, []))
        except (OSError, ValueError, TypeError):
            warnings.append('Unable to read ' + protocol + ' accounts')
    try:
        xray = load('xray-users.json', {})
        for protocol in ('vless', 'vmess', 'trojan', 'shadowsocks'):
            rows(protocol, xray.get(protocol, []))
    except (OSError, ValueError, TypeError, AttributeError):
        warnings.append('Unable to read Xray accounts')
    metrics = {'load1': None, 'cpuCount': os.cpu_count(), 'uptimeSeconds': None,
               'memoryTotal': None, 'memoryAvailable': None, 'diskTotal': None, 'diskUsed': None}
    try:
        metrics['load1'] = float((proc / 'loadavg').read_text().split()[0])
        metrics['uptimeSeconds'] = int(float((proc / 'uptime').read_text().split()[0]))
        mem = {line.split(':')[0]: int(line.split()[1]) * 1024 for line in
               (proc / 'meminfo').read_text().splitlines() if line.startswith(('MemTotal:', 'MemAvailable:'))}
        metrics.update(memoryTotal=mem.get('MemTotal'), memoryAvailable=mem.get('MemAvailable'))
    except (OSError, ValueError, IndexError):
        warnings.append('Some system metrics are unavailable')
    try:
        usage = shutil.disk_usage(disk)
        metrics.update(diskTotal=usage.total, diskUsed=usage.used)
    except OSError:
        warnings.append('Disk usage unavailable')
    return {'accounts': accounts, 'metrics': metrics, 'warnings': warnings,
            'updatedAt': dt.datetime.now(dt.timezone.utc).isoformat()}
