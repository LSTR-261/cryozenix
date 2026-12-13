set -euo pipefail

STATE_DIR="/run/sierpinski-autoshutdown"
STATE_FILE="$STATE_DIR/idle_count"
HOLD_FILE="$STATE_DIR/hold_awake"
WAKE_TS_FILE="$STATE_DIR/last_wake_ts"
MAX_IDLE_CHECKS=6    # 6 * 5 min = 30 minutes of continuous idleness
MIN_GRACE_SECS=1200  # Never auto-hibernate within 20 minutes of cold boot OR wake/resume

mkdir -p "$STATE_DIR"

mark_busy() {
  echo "0" > "$STATE_FILE"
  echo "Busy ($1) — reset idle counter."
  exit 0
}

# 0. Persistent manual hold-awake toggle (Glance `HOLD AWAKE` or `splock`)
if [[ -f "$HOLD_FILE" ]]; then
  mark_busy "manual hold-awake lock engaged ($HOLD_FILE)"
fi

# 1. Grace window after cold boot OR resume from Hibernate / Sleep
uptime_secs=$(awk '{print int($1)}' /proc/uptime)
if (( uptime_secs < MIN_GRACE_SECS )); then
  mark_busy "cold-boot grace period: ${uptime_secs}s < ${MIN_GRACE_SECS}s"
fi
if [[ -f "$WAKE_TS_FILE" ]]; then
  now_ts=$(date +%s)
  wake_ts=$(cat "$WAKE_TS_FILE" 2>/dev/null || echo "0")
  if [[ "$wake_ts" =~ ^[0-9]+$ ]] && (( now_ts - wake_ts < MIN_GRACE_SECS )); then
    mark_busy "post-wake grace period: $(( now_ts - wake_ts ))s < ${MIN_GRACE_SECS}s"
  fi
fi

# 2. Explicit systemd shutdown or sleep inhibitor locks (e.g. `sphold <command>`)
if systemd-inhibit --list --no-legend | grep -Eq '(shutdown|sleep).*block'; then
  mark_busy "systemd shutdown/sleep inhibitor active"
fi

# 3. Active user login sessions or established SSH / nix-ssh connections
if loginctl list-sessions --no-legend | grep -q .; then
  mark_busy "active login session"
fi
if ss -Htn state established '( sport = :22 )' | grep -q .; then
  mark_busy "established SSH/builder connection"
fi

# 4. Active Nix builds, rendering, encoding, containers, or CPU load > 2.0
if ps -eo user=,comm= | grep -Eq '^(nixbld[0-9]+)\b|\b(blender|ffmpeg|llama-server|conmon)\b'; then
  mark_busy "active build/render/compute/container process"
fi
load_int=$(awk '{print int($1 * 100)}' /proc/loadavg)
if (( load_int > 200 )); then
  mark_busy "1m load average > 2.00"
fi

# 5. Tesla T4 GPU utilization or active CUDA compute allocations (including warm Ollama models)
if command -v nvidia-smi >/dev/null 2>&1; then
  gpu_util=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -d ' ' || echo "0")
  if [[ "$gpu_util" =~ ^[0-9]+$ ]] && (( gpu_util > 5 )); then
    mark_busy "Tesla T4 utilization ${gpu_util}%"
  fi
  if nvidia-smi --query-compute-apps=pid --format=csv,noheader 2>/dev/null | grep -q '[0-9]'; then
    mark_busy "active CUDA compute context on Tesla T4"
  fi
fi

count=0
if [[ -f "$STATE_FILE" ]]; then
  count=$(cat "$STATE_FILE" || echo "0")
fi
count=$(( count + 1 ))
echo "$count" > "$STATE_FILE"

echo "Idle check ${count}/${MAX_IDLE_CHECKS}."
if (( count >= MAX_IDLE_CHECKS )); then
  echo "0" > "$STATE_FILE"
  if grep -q '/var/lib/swapfile' /proc/swaps 2>/dev/null; then
    echo "Reached ${MAX_IDLE_CHECKS} consecutive idle checks (~30m). Hibernating sierpinski to NVMe (0W)..."
    systemctl hibernate
  else
    echo "Reached ${MAX_IDLE_CHECKS} consecutive idle checks (~30m). Swapfile inactive — powering off..."
    systemctl poweroff
  fi
fi
