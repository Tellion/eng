# ENG · App-aligned VPN server manager

Debian 12 / Linux amd64. Supports PrimePlus VPN, Rocket Tunnel VPN and Kumasi VPN's
SSH, SlowDNS, Hysteria 1 and Xray protocol families. The optional HTTPS panel adds
resource metrics, account search, expiry filters and account management.

## Install

Clone the complete repository and run as root:

```bash
git clone https://github.com/Tellion/eng.git
cd eng
bash install-frimps.sh
```

Enter the server domain and delegated SlowDNS domain when asked. The main domain
must have a DNS-only A record pointing at the VPS. Create an NS record for the
SlowDNS child domain targeting that server hostname. HTTP port 80 must be reachable
for the webroot certificate challenge. Renewal follows the ACME path through the
gateway; it does not require stopping VPN services. No Cloudflare token is needed.
The installer registers the certificate account without an email; administrators
can add an ACME contact later using certbot.

For an unattended test install:

```bash
V6_DOMAIN=server.example.com V6_SLOWDNS_NS=ns.example.com V6_NONINTERACTIVE=1 bash install-frimps.sh
```

This changes system packages, services and routing. Use a clean VPS. Keep a root
SSH session open during installation. Administrative SSH on 22 is preserved.
Same-domain reruns preserve account stores, SlowDNS keys and the saved HY1 obfs;
domain/NS migrations are rejected until separately reviewed.

## Retained listeners

| Protocol | Ports |
|---|---|
| Administrative / direct SSH | TCP 22 |
| SSH HTTP payload / WebSocket | TCP 80, 8080, 8880, 2082, 2086 |
| SSH TLS / WSS | TCP 443 |
| SlowDNS/DNSTT to SSH | UDP 53 |
| Hysteria 1 | UDP 20000–50000, forwarded to backend 36712 |
| Xray VLESS/VMess WS, HTTPUpgrade; VLESS XHTTP | TCP 80 and 443 |
| Xray Trojan WS and gRPC; VLESS/VMess gRPC | TCP 443 |
| VLESS REALITY/Vision | TCP 443 via the TLS routing layer |
| Shadowsocks 2022 | TCP 8388 |
| BadVPN SSH UDP helper | 127.0.0.1 TCP 7300 only |
| Optional web panel | HTTPS TCP 8445 |

No OpenVPN, WireGuard, Hysteria 2, ZiVPN, Slipstream, BHTTP, HCR, UDP Custom or
SocksIP installation, firewall ranges or panel account operations remain. No
config-generator export or CloudFront feature is provided.

## Operations

Run `menu` or `frimps-v6-menu`. The menu exposes supported account tools, status,
logs, protocol-update checks and panel installation. Account changes take effect
immediately; Xray/HY1 account changes can restart their daemon and interrupt
existing sessions. There is no claim of hot reload or zero downtime.

Run `python3 protocol-releases.py check` for official stable release checks.
`protocol-versions.json` records the versions verified for this revision. Xray's
installer verifies GitHub's SHA256 asset digest. The sing-box updater verifies its
asset, validates an existing HY1 configuration and retains a previous binary.
OpenSSH/Dropbear/Nginx/HAProxy use Debian security updates. DNSTT uses its pinned,
hash-checked source; BadVPN UDPGW uses its final upstream tag and checked commit.

Health checks are bounded and observational. Systemd handles crashes; health
timers do not repeatedly restart active tunnels. Dedicated log limits/rotation
and account-expiry timers are scoped to ENG.

See [PANEL.md](PANEL.md), [PANEL-DASHBOARD.md](PANEL-DASHBOARD.md), and
[TEST-REPORT.md](TEST-REPORT.md) for panel usage and validation limits.
