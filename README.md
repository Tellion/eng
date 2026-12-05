# NewDevs Multi Script

Debian 12 amd64 recommended; run as root. The installer asks for your server domain, SlowDNS domain and optional web panel login.

Installation:

```bash
apt-get update && apt-get install -y curl
bash <(curl -fsSL https://raw.githubusercontent.com/Tellion/eng/main/install-frimps.sh)
```

For a downloaded archive, extract it and run:

```bash
chmod +x *.sh
bash ./install-frimps.sh
```

Point your server domain to the VPS IP and delegate the SlowDNS domain with an NS record before installation.

## Protocols and ports

| Service | Public ports / path |
|---|---|
| OpenSSH | TCP 22 |
| SSH HTTP payload / WebSocket | TCP 80, 8080, 8880, 2082, 2086 |
| SSH SSL / WebSocket TLS | TCP 443 |
| Xray VLESS / VMess WS and HTTPUpgrade | TCP 80 NTLS / 443 TLS |
| Xray VLESS XHTTP | TCP 80 NTLS / 443 TLS |
| Xray Trojan WebSocket | TCP 443 TLS |
| Xray VLESS REALITY + Vision | TCP 443 |
| Xray VLESS / VMess / Trojan gRPC | TCP 443 TLS, HTTP/2 |
| Shadowsocks 2022 | TCP 8388 |
| SlowDNS / DNSTT | UDP 53 |
| Hysteria 1 | UDP 20000â€“50000 |
| BadVPN | TCP 7300, localhost only |
| Optional web panel | HTTPS 8445 |

SSH and SlowDNS accounts use your chosen username and password only. Change an SSH password through the SSH accounts menu.

Menu: `menu` or `newdevs-menu`.

## Web panel installation / retry

If the web panel installation fails or you skipped it, run as root:

```bash
bash /usr/local/lib/frimps-v6/panel-install.sh
```

Or run `menu` and choose **8 — Web panel setup**.

After installation, open `https://YOUR_DOMAIN:8445`. Allow TCP port **8445** in your VPS provider's firewall.
