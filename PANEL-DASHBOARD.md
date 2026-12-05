# Advanced panel overview

The authenticated panel now includes an overview inspired by conventional SSH
management dashboards. No XPanel PHP, encoded backend, installers or assets are
used. ENG keeps its existing Python service, Unix-socket helper, HTTPS sessions,
CSRF checks, administrator authentication and account tools.

## Available

- Managed password SSH, Hysteria 1 and Xray protocol identities in one searchable
  table. SSH certificate entries are excluded from this app-aligned panel.
- Active, expired and expiring-within-three-days filters, calculated using UTC
  expiry dates. Active **does not mean connected**. Xray identities are counted
  individually, not as unique customers across protocols.
- Memory usage, root filesystem usage, uptime and one-minute load alongside CPU
  count. Load is not presented as CPU usage percentage.
- Create shortcut and per-account Renew/Delete shortcuts. These fill the existing
  account form; a shortcut does not immediately modify or delete an account.
- Refresh on sign-in, a manual refresh button, and refresh after account actions.
  Central mode sends overview requests through the existing selected-VPS bridge.
  Upgrade the target helper too; an older agent cannot supply the overview.
- Unknown dates and unreadable account stores are reported rather than shown as
  invented healthy values. Metrics are read on request, without background polling.

The helper's dashboard response is a read-only allowlist of account names,
protocols, expiry dates and resource metrics. It excludes passwords, UUIDs,
private keys and profiles. It accepts no caller-provided paths or commands.

## Scope

Traffic quotas, bandwidth accounting, online-session enforcement, reseller roles,
payments and backup/restore are not represented as implemented. The supported
protocol cleanup is now applied to installer, runtime registries, panel APIs and
menus. Live test results and remaining limits are recorded in TEST-REPORT.md.
No export or CloudFront functionality is added.

## Checks

Run from the repository with its directory on PYTHONPATH:

```text
python -m unittest discover -s tests -p panel_dashboard_test.py
python -m unittest discover -s tests -p panel_test.py
node --check panel.js
node tests/panel_ui_test.js
```

Some installation tests require a Linux environment. Successful source tests do
not establish live installation or VPN connectivity.
