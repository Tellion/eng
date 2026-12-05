#!/usr/bin/env bash
# Single supported service registry. Source this file; it has no side effects.
ENG_SERVICE_UNITS='ssh cron nginx haproxy frimps-v6-dropbear frimps-v6-ssh-backend frimps-v6-sshws frimps-v6-payloadgate frimps-v6-tlsmux frimps-v6-udp-routing frimps-slowdns hysteria1-server frimps-badvpn frimps-xray'
ENG_TIMER_UNITS='certbot.timer frimps-health.timer frimps-account-cleanup.timer frimps-xray-cleanup.timer'
