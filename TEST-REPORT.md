# Validation report — 2026-12-05

## Environment and scope

Validated on the user's authorized spare Debian 12 amd64 VPS, with a DNS-only
server domain and delegated SlowDNS child domain. This report intentionally
contains no server passwords, panel password, private keys or account profiles.
Android app sources were not changed by this ENG work.

## Source and regression checks

- Full Python discovery: **208 tests, successful, 4 opt-in/environment-specific
  skips**. Tests for deliberately removed transports were retired with those
  features; supported-profile rejection tests prevent their reintroduction.
- Real Xray transport transfer/reconnect integration enabled against the installed
  Xray, payload gateway, TLS multiplexer and Nginx binaries.
- Go tests passed for `payloadgate`, `tlsmux` and `sshws`, using verified Go 1.27.4.
- Both JavaScript suites passed: account/UI routing and dashboard filtering,
  safe text rendering, review-form shortcuts and stale-target suppression.
- Linux shell syntax, Python compilation and Git whitespace checks passed.
- Integration fixtures use isolated Nginx PID/log paths; they do not overwrite
  the running system Nginx PID file.

## Live connection checks

- External SSH password authentication and forwarded HTTP passed on direct SSH,
  HTTP payload, WebSocket 80/8080/8880/2082/2086, SSH over TLS, TLS payload and WSS.
- Five consecutive WSS reconnects with forwarded HTTP passed. TLS stream probing
  used an OpenSSL subprocess to avoid concurrent Python SSLSocket access in the
  test harness; no such harness code is part of the deployed gateways.
- External Hysteria 1 authentication and HTTPS forwarding passed at UDP range
  boundaries 20000 and 50000, and after a fresh client reconnect. A zero-account
  server rejected deliberately invalid credentials after test-account cleanup.
- SlowDNS passed a real encrypted stream through public recursive resolver
  1.1.1.1, SSH password authentication, and forwarded HTTP after DNS delegation.
- Live HTTPS panel login/logout, CSRF enforcement, credential-free dashboard,
  SSH account create/renew/list/delete, and removed-protocol/export rejection passed.
- Sixteen rapid Xray renewals and eight Hysteria renewals left their daemons active.
- A forced Hysteria validation failure restored the previous account store and
  preserved the valid running configuration.

## Installation and renewal

Installation was exercised on the initially clean VPS. Failures identified during
testing were fixed in the source, including stale firewall auditing, repeat-install
capacity handling and atomic BadVPN replacement. The subsequent full installer
rerun succeeded and hash checks confirmed preservation of SSH/Xray/HY1 account
stores, Hysteria obfuscation settings and SlowDNS private/public keys.

The ACME challenge path passed externally over HTTP and HTTPS. Certbot's actual
staging renewal simulation completed successfully using the shared webroot route.
No DNS API token or CloudFront functionality was introduced.

## Verified engine/package versions

- Xray: 26.11.9, updated from the older repository pin; official release asset digest verified.
- sing-box: 1.14.7, serving the Hysteria **1** inbound; official asset digest verified.
- DNSTT: v1.20260501.0, matching the latest upstream tag checked; source archive checksum verified.
- BadVPN UDPGW: final upstream 1.999.130 tag, commit
  `752c6b492bc6866e8af8313a6e348d5e0370fe1f` verified before building.
- Project Go compiler: 1.27.4, official archive SHA256 verified; system compiler untouched.
- Debian packages: OpenSSH 9.2p1-2+deb12u10, Dropbear 2022.83-1+deb12u3,
  Nginx 1.22.1-9+deb12u12, HAProxy 2.6.12-1+deb12u4. These are Debian security
  packages, not a claim of the latest upstream major releases.

Official upstreams: [Xray](https://github.com/XTLS/Xray-core/releases),
[sing-box](https://github.com/SagerNet/sing-box/releases),
[DNSTT](https://www.bamsoftware.com/software/dnstt/),
[BadVPN](https://github.com/ambrop72/badvpn), [Go](https://go.dev/dl/).

## Practical limits

Server/client and API tests do not establish behavior on every Android device,
carrier or network. No APK was installed or phone/carrier traffic tested in this
work. No sustained high-user-count throughput benchmark was performed, and no
internet-speed improvement is promised. BadVPN was built and its loopback service
checked; a separate Android BadVPN UDP-forwarding path was not exercised.

The pre-existing non-ENG `cloud-final` failure was left unchanged. The installer
targets clean VPSs or reruns of this supported profile; it rejects active/enabled
unsupported legacy services rather than attempting an unreviewed migration.

Temporary VPN test accounts were removed. The separate panel administrator login
is stored privately on the VPS, outside this repository. GitHub publication is authorized; consult the repository commit history for the published revision.

## Chosen credentials and Android source validation

The installer prompts for a chosen panel administrator name and confirmed password. Reinstallation offers to preserve the existing login or explicitly reset it. Live chosen-credential create/renew/delete checks passed for SSH, Hysteria 1, VLESS, VMess, Trojan, Shadowsocks 2022, and combined accounts. Persisted UUIDs, passwords and user keys matched the chosen test inputs. Temporary test accounts were removed; services stayed active. Live panel session, CSRF, dashboard, account lifecycle and retired-protocol rejection checks passed again.

PrimePlus, Rocket Tunnel and Kumasi debug APK builds succeeded from the provided source copies. All 630 resource XML files parsed. All three contain the expected Hysteria 1 authentication, obfuscation and upload/download fields. Gradle unit-test tasks had no source tests; they are not behavioural test passes. No Android source or Gradle settings were changed by this validation.

Android runtime testing remains unverified. No phone was attached. Hardware acceleration was unavailable to the installed emulator; software emulation did not reach a usable device during the test attempt. This does not establish app startup, Android VPN routing, reconnect stability or freedom from ANRs.

## Final Android build and lint results

All three source copies completed `:app:assembleDebug`, `:app:testDebugUnitTest`, `:app:assembleRelease`, and `:app:lintDebug`. Unit-test tasks were `NO-SOURCE`; there are no behavioural unit tests in those app source folders. Release builds and lint were run sequentially using command-line worker/heap settings; no Gradle file was edited.

| App | Debug APK | Release APK | Lint errors | Lint fatal | Lint warnings |
| --- | --- | --- | ---: | ---: | ---: |
| PrimePlus | Passed | Passed | 43 | 2 | 976 |
| Rocket Tunnel | Passed | Passed | 39 | 12 | 970 |
| Kumasi | Passed | Passed | 58 | 2 | 1110 |

The projects allow builds to complete with lint findings. Build success therefore does not establish lint cleanliness. Findings include API-level compatibility, RecyclerView position/sizing, resource types, thread constraints and constants. Rocket Tunnel additionally reports ten missing base color resources declared only in night resources. These findings require individual review and have not been silently suppressed or presented as fixed.

The Android app sources were tested but were not uploaded to this server repository. Full generated lint reports, build logs and the source-check summary were packaged separately for the user. No physical-device or usable-emulator session ran, so this report does not certify app startup, actual Android tunnel traffic, reconnect behaviour or freedom from ANRs.

The completed server source is published at https://github.com/Tellion/eng. Its 150 uploaded files were verified byte-for-byte against the prepared working source before this report-only update. The original eddyme23/eng repository was left unchanged.
