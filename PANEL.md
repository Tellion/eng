# ENG web administration

Install the optional panel on a configured ENG VPS with `bash panel-install.sh`.
It uses the existing domain's Let's Encrypt certificate and HTTPS port 8445.
Choose a separate administrator login with a password of at least 12 characters.
The panel login is not a Linux/VPN account. Keep access to the panel private or
restrict the port to your administration IP where practical.

The dashboard displays managed account totals, expiry states, system memory,
disk, load and uptime. Search/filter accounts and use Create, Renew or Delete.
Shortcuts fill the review form rather than immediately deleting an account.
Account actions use the same terminal tools and stores as the menu. SSH accounts
also serve WebSocket, SSL/TLS and SlowDNS. HY1 and Xray have their own account stores.

The server rejects removed protocol families, configuration exports and caller-
selected shell commands. Dashboard responses contain no passwords, UUIDs or
private keys. Account creation results may include credentials, as before;
clear results when finished. Login/session, CSRF, origin and host checks remain.

The panel adds no reseller, payment or traffic-quota feature, and does not claim
that expiry-active accounts are online. Resource readings are on-demand, not a
continuous high-frequency polling loop. The responsive UI works on narrow screens.

Central management remains optional; see CENTRAL-PANEL.md. Upgrade the helper on
each remote ENG VPS before using its dashboard. No remote protocol is installed
merely by pairing a VPS.

The test VPS login is stored privately on that VPS, outside this repository.

### Chosen logins and protocol credentials

The installer asks for your panel administrator name and a confirmed password. On reinstall, keep the current login or choose to reset it. Panel passwords remain securely hashed.

Create accounts using your own SSH or Hysteria password. VLESS/VMess use your chosen UUID; Trojan uses your password; Shadowsocks 2022 requires your base64-encoded 16-byte user key. Combined accounts ask for all three. These protocol formats are required by their respective cores. Secrets are passed to account tools through standard input, not command-line arguments.
