HOST_IP="10.200.4.198"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}"
MAC_FILE="$STATE_DIR/sierpinski.mac"
mkdir -p "$STATE_DIR"

if ! nc -z -w 1 "$HOST_IP" 22 2>/dev/null; then
  if [[ -s "$MAC_FILE" ]]; then
    echo "sierpinski ($HOST_IP): OFFLINE (WoL MAC cached: $(cat "$MAC_FILE"))"
  else
    echo "sierpinski ($HOST_IP): OFFLINE (no WoL MAC cached yet — pass once via 'spw AA:BB:CC:DD:EE:FF')"
  fi
  exit 0
fi

arp_mac=$(ip neigh show "$HOST_IP" 2>/dev/null | awk '/lladdr/ {print $5; exit}' || true)
if [[ -n "$arp_mac" ]]; then
  echo "$arp_mac" > "$MAC_FILE"
fi

echo "sierpinski ($HOST_IP): ONLINE${arp_mac:+ (MAC: $arp_mac)}"
ssh -o ConnectTimeout=2 "lstr-261@$HOST_IP" '
  echo "  Uptime / Load :$(uptime)"
  echo "  Memory        : $(free -h | awk "/^Mem:/ {print \$3 \" / \" \$2 \" used\"}")"
  echo "  /tmp (RAM)    : $(df -h /tmp | awk "NR==2 {print \$3 \" / \" \$2 \" (\" \$5 \")\"}")"
  echo "  /srv/data     : $(df -h /srv/data | awk "NR==2 {print \$3 \" / \" \$2 \" (\" \$5 \")\"}")"
  if command -v nvidia-smi >/dev/null 2>&1; then
    echo "  Tesla T4      : $(nvidia-smi --query-gpu=name,temperature.gpu,power.draw,utilization.gpu,memory.used,memory.total --format=csv,noheader)"
  fi
  idle_c=0
  [[ -f /run/sierpinski-autoshutdown/idle_count ]] && idle_c=$(cat /run/sierpinski-autoshutdown/idle_count)
  echo "  Auto-shutdown : idle check $idle_c/6 (~$(( (6 - idle_c) * 5 ))m remaining if idle)"
'
