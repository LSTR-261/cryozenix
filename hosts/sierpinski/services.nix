{
  pkgs,
  config,
  ...
}:
{
  # ── 1. Remote Nix Builder Target (for penrose & leng) ──────────────────────
  nix.sshServe = {
    enable = true;
    write = true;
    protocol = "ssh-ng";
    keys = config.users.users.lstr-261.openssh.authorizedKeys.keys;
  };

  nix.settings.trusted-users = [
    "root"
    "lstr-261"
    "nix-ssh"
  ];

  # ── 2. AI / CUDA Stack (Tesla T4 16 GB + 256 GB DDR4 ECC) ──────────────────
  services.ollama = {
    enable = true;
    package = pkgs.ollama-cuda;
    host = "0.0.0.0";
    port = 11434;
    environmentVariables = {
      # Unload models after 15m idle so T4 drops to P8 idle & allows auto-poweroff
      OLLAMA_KEEP_ALIVE = "15m";
      OLLAMA_FLASH_ATTENTION = "1";
    };
  };

  services.open-webui = {
    enable = true;
    host = "0.0.0.0";
    port = 8080;
    environment = {
      OLLAMA_API_BASE_URL = "http://127.0.0.1:11434";
      WEBUI_URL = "https://ai.lstr-261.eu";
    };
  };

  # ── 3. Automatic Idle-Shutdown Failsafe (200W idle protection) ─────────────
  # Checks every 5m after a 20m boot grace window; powers off after 6 consecutive
  # idle checks (~30m continuous idle). Hold awake anytime via `sphold <cmd>`.
  systemd.services.sierpinski-autoshutdown = {
    description = "Power off sierpinski automatically when continuously idle";
    path = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.gnugrep
      pkgs.procps
      pkgs.iproute2
      pkgs.systemd
      config.hardware.nvidia.package.bin
    ];
    serviceConfig = {
      Type = "oneshot";
      RuntimeDirectory = "sierpinski-autoshutdown";
      RuntimeDirectoryPreserve = "yes";
    };
    script = ''
      set -euo pipefail

      STATE_FILE="/run/sierpinski-autoshutdown/idle_count"
      MAX_IDLE_CHECKS=6 # 6 * 5 min = 30 minutes of continuous idleness
      MIN_UPTIME_SECS=1200 # Never shut down within first 20 minutes after boot

      mark_busy() {
        echo "0" > "$STATE_FILE"
        echo "Busy ($1) — reset idle counter."
        exit 0
      }

      uptime_secs=$(awk '{print int($1)}' /proc/uptime)
      if (( uptime_secs < MIN_UPTIME_SECS )); then
        mark_busy "boot grace period: ''${uptime_secs}s < ''${MIN_UPTIME_SECS}s"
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
          mark_busy "Tesla T4 utilization ''${gpu_util}%"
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

      echo "Idle check ''${count}/''${MAX_IDLE_CHECKS}."
      if (( count >= MAX_IDLE_CHECKS )); then
        echo "Reached ''${MAX_IDLE_CHECKS} consecutive idle checks (~30m). Powering off sierpinski..."
        systemctl poweroff
      fi
    '';
  };

  systemd.timers.sierpinski-autoshutdown = {
    description = "Periodic idle check for sierpinski auto-poweroff";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "20min";
      OnUnitActiveSec = "5min";
      AccuracySec = "30s";
    };
  };
}
