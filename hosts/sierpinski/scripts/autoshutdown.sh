set -euo pipefail

STATE_FILE="/run/sierpinski-autoshutdown/idle_count"
MAX_IDLE_CHECKS=6    # 6 * 5 min = 30 minutes of continuous idleness
MIN_UPTIME_SECS=1200 # Never shut down within first 20 minutes after boot

mark_busy() {
  echo "0" > "$STATE_FILE"
  echo "Busy ($1) — reset idle counter."
  exit 0
}

uptime_secs=$(awk '{print int($1)}' /proc/uptime)
if (( uptime_secs < MIN_UPTIME_SECS )); then
  mark_busy "boot grace period: ${uptime_secs}s < ${MIN_UPTIME_SECS}s"
fi

# 1. Explicit systemd shutdown inhibitor locks (e.g. `sphold <command>`)
if systemd-inhibit --list --no-legend | grep -Eq 'shutdown.*block'; then
  mark_busy "systemd shutdown inhibitor active"
fi

# 2. Active user login sessions or established SSH / nix-ssh connections
if loginctl list-sessions --no-legend | grep -q .; then
  mark_busy "active login session"
fi
if ss -Htn state established '( sport = :22 )' | grep -q .; then
  mark_busy "established SSH/builder connection"
fi

# 3. Active Nix builds, rendering, encoding, or CPU load > 2.0
if ps -eo user=,comm= | grep -Eq '^(nixbld[0-9]+)\b|\b(blender|ffmpeg|llama-server)\b'; then
  mark_busy "active build/render/compute process"
fi
load_int=$(awk '{print int($1 * 100)}' /proc/loadavg)
if (( load_int > 200 )); then
  mark_busy "1m load average > 2.00"
fi

# 4. Tesla T4 GPU utilization or active CUDA compute allocations (including warm Ollama models)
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
  echo "Reached ${MAX_IDLE_CHECKS} consecutive idle checks (~30m). Powering off sierpinski..."
  systemctl poweroff
fi
