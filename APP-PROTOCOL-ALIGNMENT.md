# App protocol scope

This revision targets the user's PrimePlus, Rocket Tunnel and Kumasi sources,
whose generators offer SSH, UDP/Hysteria 1, SlowDNS and V2Ray server families.
It does not use the earlier TG/GT/GV/VC feature catalogue as an app contract.

SSH password accounts work through direct SSH, payload, WebSocket and TLS.
SlowDNS uses its existing SSH credentials and DNSTT public key/domain. Hysteria 1
uses obfs/auth and the existing UDP range. Client speed settings default to 100
Mbps in the generators; server-side ceilings remain independently configurable.
Xray retains compatible VLESS, VMess, Trojan and Shadowsocks transports. Non-TLS
port 80 is retained for VLESS/VMess WS/HTTPUpgrade and VLESS XHTTP.

No config export or CloudFront additions. No Android source files are changed by
this server repository. Server tests are not substitutes for phone/carrier tests.
