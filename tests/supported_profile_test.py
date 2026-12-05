import hashlib
import importlib.util
import json
from pathlib import Path
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]


def load(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), ROOT / (name + '.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class SupportedProfileTests(unittest.TestCase):
    def test_removed_protocols_and_exports_rejected(self):
        helper = load('panel-helper')
        for protocol in ['openvpn', 'wireguard', 'hysteria2', 'zivpn', 'slipstream', 'bhttp', 'hcr', 'udp-custom', 'socksip']:
            with self.subTest(protocol=protocol), patch.object(helper, 'script') as script:
                with self.assertRaises(ValueError):
                    helper.dispatch({'protocol': protocol, 'action': 'create', 'name': 'test', 'password': 'secret'})
                script.assert_not_called()
        for action in ['export', 'share']:
            with self.assertRaises(ValueError):
                helper.dispatch({'protocol': 'ssh', 'action': action, 'name': 'test'})

    def test_installer_uses_only_supported_installers(self):
        source = (ROOT / 'install-frimps.sh').read_text()
        for forbidden in ['openvpn-install', 'wireguard-accounts', 'hysteria2-install', 'zivpn-install', 'slipstream-install', 'bhttp-install', 'hcr-install', 'udp-custom-install', 'socksip-install']:
            self.assertNotIn(forbidden, source)
        for required in ['slowdns-install.sh', 'hysteria1-install.sh', 'xray-install.sh', 'install-badvpn.sh']:
            self.assertIn(required, source)
        self.assertNotIn('cloudfront', source.lower())

    def test_udp_policy_has_only_hysteria_range(self):
        source = (ROOT / 'udp-routing.sh').read_text()
        self.assertIn('udp dport 20000-50000 dnat to :36712', source)
        for removed in ['6000-19999', '1195-3999', '50001-65535', '1194, 4000']:
            self.assertNotIn(removed, source)

    def test_releases_are_stable_and_digests_checked(self):
        updater = load('protocol-releases')
        with patch.object(updater, 'fetch', return_value=json.dumps({'prerelease': True}).encode()):
            with self.assertRaises(ValueError):
                updater.release('xray')
        data = {'assets': [{'name': 'binary', 'digest': 'sha256:' + hashlib.sha256(b'good').hexdigest(), 'browser_download_url': 'https://example.test/binary'}]}
        with patch.object(updater, 'fetch', return_value=b'tampered'):
            with self.assertRaises(ValueError):
                updater.verified_asset(data, 'binary')
        with patch.object(updater, 'fetch', return_value=b'good'):
            self.assertEqual(updater.verified_asset(data, 'binary'), b'good')

    def test_certificate_renewal_does_not_need_gateway_shutdown(self):
        self.assertIn('--webroot', (ROOT / 'install-frimps.sh').read_text())
        self.assertIn('/.well-known/acme-challenge/', (ROOT / 'payloadgate/main.go').read_text())
        self.assertIn('root /var/www/eng-acme', (ROOT / 'render-routing.sh').read_text())

    def test_panel_has_no_removed_options(self):
        html = (ROOT / 'panel.html').read_text()
        for value in ['openvpn', 'wireguard', 'hysteria2', 'zivpn', 'certificate', 'export', 'share']:
            self.assertNotIn('option value="' + value + '"', html)


if __name__ == '__main__':
    unittest.main()
