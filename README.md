# NewDevs Multi Script

Use an amd64 VPS running systemd; run as root. The installer asks for your server domain, SlowDNS domain, ZeroSSL account email and optional web panel login.

| Operating system | Validation |
|---|---|
| Debian 12 | Live installation and protocol checks passed |
| Debian 13 | Compatibility added; live validation pending |
| Ubuntu 22.04 LTS | Live installation and protocol checks passed |
| Ubuntu 24.04 LTS | Compatibility added; live validation pending |

Other releases and architectures are rejected. On Ubuntu, the installer enables the official Universe repository for dependencies.

Ubuntu 22.04 uses the signed nginx.org stable packages to avoid gRPC stream truncation in its older distribution Nginx.

Installation:

```bash
apt-get update && apt-get install -y curl
bash <(curl -fsSL https://raw.githubusercontent.com/Tellion/eng/main/install-frimps.sh)
```

For a downloaded archive, extract it and run:

```bash
bash ./install-frimps.sh
```

Point your server domain to the VPS IP and delegate the SlowDNS domain with an NS record before installation.

Certificates use ZeroSSL's free ACME service with automatic renewal. Enter your own email when prompted (or set `V6_ZEROSSL_EMAIL`). Registration credentials are kept in a root-only file and reused. An existing Let's Encrypt certificate is replaced with ZeroSSL on the next installer run; certificate paths stay the same. Securely back up `/etc/letsencrypt` and `/etc/frimps-v6/zerossl-account.json` before rebuilding the VPS.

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

VLESS also has encrypted port-80 WebSocket, HTTPUpgrade and XHTTP links labelled **VLESS-ENCRYPTION**. These work with current Xray clients while keeping your chosen UUID. The installer generates a separate encryption key pair once and preserves it on updates. Existing TLS, REALITY and older port-80 links remain available; current Xray clients require the encrypted links when using public port 80.

SSH and SlowDNS accounts use your chosen username and password only. Change an SSH password through the SSH accounts menu.

Set Hysteria's **default OBFS** in the Hysteria menu (**6: Set / change default OBFS**) or the panel's **Set / change default OBFS** operation. Account creation asks only for auth and validity and displays the saved OBFS afterward. No Hysteria username is required. You can change the default at any time; this restarts the UDP listener, and all clients must use the new OBFS. Account auth and expiry are preserved. Before the first account is created, no Hysteria UDP listener accepts connections. Updates preserve existing credentials.

Menu: `menu` or `newdevs-menu`.

## Web panel installation / retry

If the panel installation fails or you skipped it, run as root:

```bash
bash /usr/local/lib/frimps-v6/panel-install.sh
```

Or run `menu` and choose **8 — Web Panel Setup / Retry**.

Choose your administrator name and a password of 4–256 characters. The installer displays the panel URL and login after successful installation. Root can view them again with **9 — Web Panel Login Details**. The saved password is stored in a separate root-only file.

Open `https://YOUR_DOMAIN:8445` and allow TCP **8445** in your provider firewall. To change the login, run the panel installer with `--reset-password`.

Use **Details** to view account connection information and Xray links, **Edit** to change credentials, and **Renew** to change validity. VLESS/VMess accounts can use an automatically generated UUID or your own UUID. Editing a combined Xray account updates its linked identities together.

New or changed SSH passwords are encrypted for administrator viewing in both the panel and menu. Securely back up the SSH account store together with `/etc/frimps-v6/ssh-password.key`; the key is root-only. Older accounts need their password set once before Details can display it. Password changes made outside this manager must also be saved again through Edit. Menu details: SSH **6**, Hysteria **7**, each Xray account section **5** (including combined accounts).

## Source folders

`setup/` installation and routing; `menu/` terminal menus; `protocols/` SSH, SlowDNS, Hysteria and Xray; `panel/` web panel; `maintenance/` health and cleanup; `lib/` shared helpers; `config/` manifests; `gateways/` gateway source code.

Run the top-level installer. It prepares the grouped sources automatically and keeps installed service paths unchanged.
