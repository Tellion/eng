"""Overview data must be accurate and never expose credentials."""
import importlib.util
import datetime as dt
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from panel_dashboard import overview


class OverviewTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.proc = self.root / 'proc'
        self.proc.mkdir()
        (self.proc / 'loadavg').write_text('0.25 0.1 0.1 1/5 1')
        (self.proc / 'uptime').write_text('90061.1 1.0')
        (self.proc / 'meminfo').write_text('MemTotal: 1024 kB\nMemAvailable: 512 kB\n')

    def write(self, filename, rows):
        (self.root / filename).write_text(json.dumps(rows))

    def test_expiry_boundaries_and_no_credential_leaks(self):
        today = dt.datetime.now(dt.timezone.utc).date()
        self.write('ssh-users.json', [{'name': str(offset), 'expiresAt':
                   (today + dt.timedelta(days=offset)).isoformat(), 'password': 'PRIVATE',
                   'privateKey': 'SECRET'} for offset in (-1, 0, 3, 4)])
        result = overview(self.root, self.proc, self.root)
        self.assertEqual([r['status'] for r in result['accounts']], ['expired', 'expiring', 'expiring', 'active'])
        self.assertNotIn('PRIVATE', json.dumps(result))
        self.assertNotIn('SECRET', json.dumps(result))
        self.assertEqual(result['metrics']['memoryTotal'], 1048576)
        self.assertEqual(result['metrics']['uptimeSeconds'], 90061)

    def test_missing_services_are_empty_not_failures(self):
        result = overview(self.root, self.proc, self.root)
        self.assertEqual(result['accounts'], [])
        self.assertEqual(result['warnings'], [])

    def test_bad_store_does_not_hide_other_protocols(self):
        (self.root / 'ssh-users.json').write_text('broken')
        self.write('hysteria1-users.json', [{'name': 'udp', 'expiresAt': '2099-01-01', 'password': 'hidden'}])
        result = overview(self.root, self.proc, self.root)
        self.assertEqual(result['accounts'][0]['name'], 'udp')
        self.assertEqual(len(result['warnings']), 1)

    def test_invalid_expiry_is_unknown(self):
        self.write('ssh-users.json', [{'name': 'bad-date', 'expiresAt': 'invalid'}])
        self.assertEqual(overview(self.root, self.proc, self.root)['accounts'][0]['status'], 'unknown')

    def test_xray_identity_and_certificate_separation(self):
        self.write('ssh-users.json', [{'name': 'certificate', 'expiresAt': '2099-01-01', 'accountType': 'certificate'}])
        self.write('xray-users.json', {'vless': [{'name': 'vless-user', 'expiresAt': '2099-01-01', 'uuid': 'PRIVATE'}]})
        result = overview(self.root, self.proc, self.root)
        self.assertEqual([r['protocol'] for r in result['accounts']], ['vless'])
        self.assertNotIn('PRIVATE', json.dumps(result))

    def test_bridge_rejects_dashboard_arguments(self):
        spec = importlib.util.spec_from_file_location('bridge', ROOT / 'panel-helper.py')
        bridge = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(bridge)
        with self.assertRaises(ValueError):
            bridge.dispatch({'action': 'dashboard', 'name': '../../etc/shadow'})


if __name__ == '__main__':
    unittest.main()
