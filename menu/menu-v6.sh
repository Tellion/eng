#!/usr/bin/env bash
# NewDevs terminal presentation; account operations remain in their own tools.
set -uo pipefail
script_path="$(readlink -f -- "${BASH_SOURCE[0]}")"
script_dir="$(cd -- "$(dirname -- "$script_path")" && pwd)"
state_dir="${V6_STATE_DIR:-/etc/frimps-v6}"
if [[ -t 1 && ${TERM:-dumb} != dumb ]]; then
 CYAN=$'\033[1;36m'; YELLOW=$'\033[1;33m'; WHITE=$'\033[1;37m'; GREEN=$'\033[1;32m'; BOLD=$'\033[1m'; NC=$'\033[0m'
else
 CYAN= YELLOW= WHITE= GREEN= BOLD= NC=
fi
line() { printf '%b══════════════════════════════════════════════════════════════%b\n' "$CYAN" "$NC"; }
menu_title() { line; printf '                 %b%s%b\n' "$BOLD" "$1" "$NC"; line; }
item() { printf '  [%b%02d%b] %s\n' "$YELLOW" "$1" "$NC" "$2"; }
back_item() { item 0 Back; }
clear_screen() { [[ ! -t 1 || ${TERM:-dumb} == dumb ]] || printf '\033[2J\033[H'; }
pause() { if [[ -t 0 ]]; then printf '\n'; read -r -p 'Press Enter to continue... ' _ || true; fi; }
read_option() {
 local entered
 read -r -p '  Select an option: ' entered || return 1
 if [[ $entered =~ ^[0-9]{1,9}$ ]]; then entered=$((10#$entered)); fi
 printf -v "$1" '%s' "$entered"
}
run_action() { local status=0; "$@" || status=$?; ((status == 0)) || printf 'Operation failed (status %s).\n' "$status"; pause; }
port_row() { printf '  %b%-15s%b %-19s %b%-12s%b %s\n' "$WHITE" "$1" "$NC" "$2" "$WHITE" "$3" "$NC" "$4"; }
show_header() {
 local os_name arch cores server_ip ram cpu domain
 os_name="$(. /etc/os-release; printf '%s %s' "${ID:-Linux}" "${VERSION_ID:-}")"
 arch="$(uname -m)"; cores="$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf '?')"
 server_ip="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src") {print $(i+1); exit}}')"
 ram="$(free -m 2>/dev/null | awk '/^Mem:/ {printf "%s/%s MB",$3,$2}')"
 cpu="$(awk '{print $1}' /proc/loadavg 2>/dev/null)"
 domain='Not configured'
 if [[ -s "$state_dir/routes.json" ]]; then domain="$(jq -r '.primaryDomain // "Not configured"' "$state_dir/routes.json" 2>/dev/null)"; fi
 menu_title 'NewDevs VPN MANAGER'
 printf '  OS: %-18s Arch: %-12s Cores: %s\n' "${os_name^^}" "$arch" "$cores"
 printf '  IP: %-18s Time: %s UTC\n' "${server_ip:-Not detected}" "$(date -u +%H:%M)"
 printf '  Domain: %s\n' "$domain"
 printf '%b----------------------- PROTOCOL PORTS ------------------------%b\n' "$CYAN" "$NC"
 port_row 'SSH:' '22' 'SlowDNS:' '53 UDP'
 port_row 'SSH Payload:' '80,8080,8880' 'SSL / WSS:' '443'
 port_row 'SSH WebSocket:' '80,8080,8880,2082,2086' '' ''
 port_row 'Hysteria 1:' '20000-50000 UDP' 'Xray:' '80 / 443'
 port_row 'Shadowsocks:' '8388 TCP' 'Web panel:' '8445 (optional)'
 printf '  BadVPN helper: 127.0.0.1:7300 (local only)\n'
 printf '%b---------------------- SYSTEM RESOURCES ----------------------%b\n' "$CYAN" "$NC"
 printf '  RAM: %-22s Load (1 min): %s\n' "${ram:-Not available}" "${cpu:-Not available}"
 line
}
pick_account() {
 local store="$1" rows choice index
 local -a names=()
 account=''
 [[ -s "$store" ]] || { echo 'No managed accounts available.'; return 1; }
 rows="$(jq -r 'if type == "array" then .[].name else error("invalid account store") end' "$store")" || { echo 'Cannot read account list.'; return 1; }
 [[ -n "$rows" ]] || { echo 'No managed accounts available.'; return 1; }
 mapfile -t names <<<"$rows"
 menu_title 'SELECT ACCOUNT'
 for index in "${!names[@]}"; do item "$((index+1))" "${names[$index]}"; done
 back_item
 read_option choice || return 1
 [[ $choice != 0 ]] || return 1
 if [[ ! $choice =~ ^[0-9]{1,9}$ ]] || ((choice < 1 || choice > ${#names[@]})); then echo 'Invalid selection.'; return 1; fi
 account="${names[$((choice-1))]}"
}
account_menu() {
 local family="$1" script store choice account validity confirm
 if [[ $family == ssh ]]; then script=ssh-accounts.sh; store="$state_dir/ssh-users.json"; else script=hysteria1-accounts.sh; store="$state_dir/hysteria1-users.json"; fi
 while true; do
  clear_screen
  if [[ $family == ssh ]]; then menu_title 'SSH ACCOUNT MANAGEMENT'; else menu_title 'HYSTERIA 1 ACCOUNT MANAGEMENT'; fi
  item 1 'Create account'; item 2 'Renew account'; item 3 'Delete account'; item 4 'List accounts'
  [[ $family != ssh ]] || { item 5 'Change password'; item 6 'Full account details'; }
  [[ $family == ssh ]] || { item 5 'Show default OBFS'; item 6 'Set / change default OBFS'; item 7 'Full account details'; }
  back_item
  read_option choice || return
  case "$choice" in
   1) if [[ $family == ssh ]]; then read -r -p 'Username: ' account || return; else account=''; fi; read -r -p 'Validity (days): ' validity || return; run_action bash "$script_dir/$script" create "$account" "$validity" ;;
   2) if pick_account "$store"; then read -r -p 'Validity (days): ' validity || return; run_action bash "$script_dir/$script" renew "$account" "$validity"; fi ;;
   3) if pick_account "$store"; then read -r -p "Delete $account? Type YES: " confirm || return; [[ $confirm != YES ]] || run_action bash "$script_dir/$script" delete "$account"; fi ;;
   4) run_action bash "$script_dir/$script" list ;;
   5) if [[ $family == ssh ]]; then if pick_account "$store"; then run_action bash "$script_dir/$script" password "$account"; fi; else run_action bash "$script_dir/$script" obfs; fi ;;
   6) if [[ $family == hysteria1 ]]; then run_action bash "$script_dir/$script" obfs --interactive; else if pick_account "$store"; then run_action bash "$script_dir/$script" details "$account"; fi; fi ;;
   7) if [[ $family == hysteria1 ]]; then if pick_account "$store"; then run_action bash "$script_dir/$script" details "$account"; fi; else echo 'Invalid option.'; fi ;;
   0) return ;;
   *) echo 'Invalid option.' ;;
  esac
 done
}
while true; do
 clear_screen; show_header
 item 1 'SSH Account Management (SSH / SlowDNS)'
 item 2 'Hysteria 1 Account Management (UDP)'
 item 3 'Xray Account Management'
 item 4 'Service Health'
 item 5 'Monitor Active Connections'
 item 6 'Protocol Logs'
 item 7 'Check Protocol Updates'
 item 8 'Web Panel Setup / Retry'
 item 9 'Web Panel Login Details'
 item 0 Exit
 printf '\n'
 read_option choice || exit 0
 case "$choice" in
  1) account_menu ssh ;; 2) account_menu hysteria1 ;;
  3) run_action bash "$script_dir/xray-menu.sh" ;;
  4) run_action bash "$script_dir/protocol-health-v6.sh" ;;
  5) run_action bash "$script_dir/maintenance-v6.sh" monitor ;;
  6) run_action bash "$script_dir/maintenance-v6.sh" logs ;;
  7) run_action python3 "$script_dir/protocol-releases.py" check ;;
  8) run_action bash "$script_dir/panel-install.sh" ;;
  9) run_action python3 "$script_dir/panel-install.py" --show-access ;;
  0) exit 0 ;; *) echo 'Invalid option.' ;;
 esac
done
