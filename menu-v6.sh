#!/usr/bin/env bash
set -uo pipefail
dir="$(cd -- "$(dirname "$0")" && pwd)"
while true; do
 printf '\nNewDevs Â· SSH / SlowDNS / Hysteria 1 / Xray\n1) SSH accounts\n2) Hysteria 1 accounts\n3) Xray accounts\n4) Service health\n5) Connections\n6) Logs\n7) Check protocol updates\n8) Web panel setup\n0) Exit\n'
 read -r -p 'Select: ' choice || exit
 case "$choice" in
  1|2)
   if [[ $choice == 1 ]]; then script=ssh-accounts.sh; else script=hysteria1-accounts.sh; fi
   if [[ $choice == 1 ]]; then read -r -p 'Action (list/create/renew/password/delete): ' action; else read -r -p 'Action (list/create/renew/delete): ' action; fi
   case "$action" in list) bash "$dir/$script" list;; create|renew|password|delete)
    read -r -p 'Account name: ' name
    if [[ $action == delete ]]; then read -r -p "Delete $name? Type YES: " ok; [[ $ok == YES ]] && bash "$dir/$script" delete "$name"
    elif [[ $action == password && $choice == 1 ]]; then bash "$dir/$script" password "$name"
    elif [[ $action == password ]]; then echo 'Invalid action'
    else read -r -p 'Validity days: ' days; bash "$dir/$script" "$action" "$name" "$days"; fi;; *) echo 'Invalid action';; esac ;;
  3) bash "$dir/xray-menu.sh";; 4) bash "$dir/protocol-health-v6.sh";; 5) bash "$dir/maintenance-v6.sh" monitor;; 6) bash "$dir/maintenance-v6.sh" logs;; 7) python3 "$dir/protocol-releases.py" check;; 8) bash "$dir/panel-install.sh";; 0) exit;; *) echo 'Invalid selection';;
 esac
done
