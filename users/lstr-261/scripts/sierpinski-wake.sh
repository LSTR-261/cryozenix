HOST_IP="10.200.4.161"
BROADCAST_IP="10.200.4.255"
RELAY_HOST="leng"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}"
MAC_FILE="$STATE_DIR/sierpinski.mac"
WAIT=true

mkdir -p "$STATE_DIR"

for arg in "$@"; do
  case "$arg" in
    --no-wait|-n)
      WAIT=false
      ;;
    --help|-h)
      echo "Usage: sierpinski-wake [MAC_ADDRESS] [--no-wait]"
      echo "  Sends Wake-on-LAN to sierpinski ($HOST_IP) and waits for its ~2m 45s POST + resume/boot."
      echo "  Automatically relays WoL via $RELAY_HOST when outside 10.200.4.0/24."
      echo "  MAC address is cached in $MAC_FILE (auto-learned once reachable on LAN)."
      exit 0
      ;;
    *)
      if [[ "$arg" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]]; then
        echo "$arg" > "$MAC_FILE"
        echo "Saved sierpinski MAC ($arg) to $MAC_FILE"
      else
        echo "Unknown argument or invalid MAC: $arg" >&2
        exit 1
      fi
      ;;
  esac
done

on_home_lan() {
  ip -4 -o addr show 2>/dev/null | grep -q ' 10\.200\.4\.'
}

learn_mac() {
  local arp_mac
  arp_mac=$(ip neigh show "$HOST_IP" 2>/dev/null | awk '/lladdr/ {print $5; exit}' || true)
  if [[ -n "$arp_mac" ]]; then
    echo "$arp_mac" > "$MAC_FILE"
  fi
}

if nc -z -w 1 "$HOST_IP" 22 2>/dev/null; then
  learn_mac
  echo "sierpinski ($HOST_IP) is already online!"
  exit 0
fi

if on_home_lan; then
  learn_mac
  if [[ ! -s "$MAC_FILE" ]]; then
    echo "No cached MAC address for sierpinski yet." >&2
    echo "Boot sierpinski once and run 'sps', or pass it once: spw AA:BB:CC:DD:EE:FF" >&2
    exit 1
  fi

  MAC=$(tr -d '[:space:]' < "$MAC_FILE")
  echo "Sending Wake-on-LAN magic packet to sierpinski ($MAC via $BROADCAST_IP)..."
  wakeonlan -i "$BROADCAST_IP" "$MAC" >/dev/null
  wakeonlan "$MAC" >/dev/null
else
  MAC=""
  if [[ -s "$MAC_FILE" ]]; then
    MAC=$(tr -d '[:space:]' < "$MAC_FILE")
  fi
  echo "Outside 10.200.4.0/24 — relaying Wake-on-LAN via $RELAY_HOST..."
  ssh -o ConnectTimeout=5 "lstr-261@$RELAY_HOST" "sierpinski-wake --no-wait${MAC:+ $MAC}"
fi

if ! $WAIT; then
  exit 0
fi

echo "Waiting for sierpinski ($HOST_IP) ~2m 45s POST + resume/boot (Ctrl-C to background)..."
start_ts=$(date +%s)
while ! nc -z -w 2 "$HOST_IP" 22 2>/dev/null; do
  now_ts=$(date +%s)
  elapsed=$(( now_ts - start_ts ))
  printf "\r  Elapsed: %02dm %02ds " $(( elapsed / 60 )) $(( elapsed % 60 ))
  if (( elapsed > 1200 )); then
    printf "\nTimed out after 20 minutes waiting for %s.\n" "$HOST_IP" >&2
    exit 1
  fi
  sleep 5
done

learn_mac
total=$(( $(date +%s) - start_ts ))
msg=$(printf "sierpinski is online! (booted in %dm %02ds)" $(( total / 60 )) $(( total % 60 )))
printf "\n%s\n" "$msg"
notify-send "Sierpinski Online" "$msg" 2>/dev/null || true
