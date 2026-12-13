{ pkgs, ... }:
let
  s23Script = pkgs.writeText "sierpinski-control.py" ''
    import json
    import os
    import re
    import socket
    import subprocess
    import threading
    import time
    from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

    HOST_IP = "10.200.4.161"
    BROADCAST_IP = "10.200.4.255"
    STATE_DIR = os.path.expanduser("~/.local/state")
    MAC_FILE = os.path.join(STATE_DIR, "sierpinski.mac")
    CACHE_TTL = 20.0
    WAKE_WINDOW = 900.0  # ~15m window for dual-Xeon POST + boot

    lock = threading.Lock()
    state = {
        "cache_ts": 0.0,
        "cache_data": None,
        "wake_ts": 0.0,
        "last_mode": "OFFLINE",  # OFFLINE | SUSPENDED
    }

    REMOTE_PROBE = r"""
    awk '{
      u=int($1); d=int(u/86400); h=int((u%86400)/3600); m=int((u%3600)/60);
      if (d>0) printf "UPTIME=%dd %02dh %02dm\n", d, h, m;
      else printf "UPTIME=%02dh %02dm\n", h, m;
    }' /proc/uptime
    awk '{printf "LOAD=%s / %s\n", $1, $2}' /proc/loadavg
    free -b | awk '/^Mem:/ {
      used=$3/1073741824; tot=$2/1073741824; pct=($2>0)?int($3*100/$2):0;
      printf "MEM=%.1f / %.0f GiB|%d\n", used, tot, pct
    }'
    df -h /srv/data | awk 'NR==2 {gsub(/%/,"",$5); printf "DISK=%s / %s|%s\n", $3, $2, $5}'
    if command -v nvidia-smi >/dev/null 2>&1; then
      nvidia-smi --query-gpu=name,temperature.gpu,power.draw,utilization.gpu,memory.used,memory.total \
        --format=csv,noheader,nounits 2>/dev/null | head -n1 | awk -F', *' '{
          vpct=($6>0)?int($5*100/$6):0;
          printf "GPU=%s|%s|%s|%s|%.1f / %.0f GiB|%d\n", $1, $2, $3, $4, $5/1024, $6/1024, vpct
        }'
    fi
    ic=0
    [ -f /run/sierpinski-autoshutdown/idle_count ] && ic=$(cat /run/sierpinski-autoshutdown/idle_count 2>/dev/null || echo 0)
    printf "IDLE=%s|%d\n" "$ic" "$(( (6 - ic) * 5 ))"
    """

    def read_mac():
        if os.path.isfile(MAC_FILE):
            with open(MAC_FILE, "r", encoding="utf-8") as f:
                m = f.read().strip()
                if re.match(r"^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$", m):
                    return m
        return ""

    def learn_mac():
        try:
            out = subprocess.check_output(["ip", "neigh", "show", HOST_IP], text=True, timeout=2)
            for line in out.splitlines():
                parts = line.split()
                if "lladdr" in parts:
                    idx = parts.index("lladdr")
                    if idx + 1 < len(parts):
                        mac = parts[idx + 1].strip()
                        if re.match(r"^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$", mac):
                            os.makedirs(STATE_DIR, exist_ok=True)
                            with open(MAC_FILE, "w", encoding="utf-8") as f:
                                f.write(mac + "\n")
                            return mac
        except Exception:
            pass
        return read_mac()

    def tcp_reachable():
        try:
            with socket.create_connection((HOST_IP, 22), timeout=0.8):
                return True
        except OSError:
            return False

    def ssh_cmd(cmd, timeout=4):
        return subprocess.run(
            [
                "ssh",
                "-o", "BatchMode=yes",
                "-o", "ConnectTimeout=2",
                "-o", "StrictHostKeyChecking=accept-new",
                "-o", "ControlMaster=no",
                "-o", "ControlPath=none",
                f"lstr-261@{HOST_IP}",
                cmd,
            ],
            capture_output=True,
            text=True,
            timeout=timeout,
        )

    def probe_status(force=False):
        now = time.time()
        with lock:
            if not force and state["cache_data"] and (now - state["cache_ts"] < CACHE_TTL):
                return state["cache_data"]
            wake_ts = state["wake_ts"]
            last_mode = state["last_mode"]

        if not tcp_reachable():
            mac = read_mac()
            booting = (wake_ts > 0) and ((now - wake_ts) < WAKE_WINDOW)
            elapsed_s = int(now - wake_ts) if booting else 0
            data = {
                "online": False,
                "booting": booting,
                "state": "BOOTING" if booting else last_mode,
                "host": HOST_IP,
                "mac": mac,
                "mac_cached": bool(mac),
                "wake_elapsed": f"{elapsed_s // 60:02d}m {elapsed_s % 60:02d}s" if booting else "",
            }
            with lock:
                state["cache_ts"] = now
                state["cache_data"] = data
            return data

        mac = learn_mac()
        parsed = {
            "online": True,
            "booting": False,
            "state": "ONLINE",
            "host": HOST_IP,
            "mac": mac,
            "mac_cached": bool(mac),
            "uptime": "--",
            "load": "--",
            "mem_text": "--",
            "mem_pct": 0,
            "disk_text": "--",
            "disk_pct": 0,
            "gpu_name": "Tesla T4",
            "gpu_temp": "--",
            "gpu_power": "--",
            "gpu_util": 0,
            "vram_text": "--",
            "vram_pct": 0,
            "idle_checks": "0",
            "idle_rem": "30",
        }
        try:
            res = ssh_cmd(REMOTE_PROBE, timeout=4)
            if res.returncode == 0:
                for line in res.stdout.splitlines():
                    if "=" not in line:
                        continue
                    k, v = line.split("=", 1)
                    if k == "UPTIME":
                        parsed["uptime"] = v
                    elif k == "LOAD":
                        parsed["load"] = v
                    elif k == "MEM":
                        t, p = v.split("|", 1)
                        parsed["mem_text"], parsed["mem_pct"] = t, int(p)
                    elif k == "DISK":
                        t, p = v.split("|", 1)
                        parsed["disk_text"], parsed["disk_pct"] = t, int(p)
                    elif k == "GPU":
                        gn, gt, gp, gu, vt, vp = v.split("|", 5)
                        parsed.update({
                            "gpu_name": gn,
                            "gpu_temp": gt,
                            "gpu_power": gp,
                            "gpu_util": int(float(gu)),
                            "vram_text": vt,
                            "vram_pct": int(vp),
                        })
                    elif k == "IDLE":
                        ic, ir = v.split("|", 1)
                        parsed["idle_checks"], parsed["idle_rem"] = ic, ir
        except Exception:
            pass

        with lock:
            state["wake_ts"] = 0.0
            state["last_mode"] = "OFFLINE"
            state["cache_ts"] = now
            state["cache_data"] = parsed
        return parsed

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            return

        def _json(self, code, payload):
            raw = json.dumps(payload).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self):
            if self.path.startswith("/api/s23/status"):
                force = "force=1" in self.path
                self._json(200, probe_status(force=force))
                return
            self._json(404, {"ok": False, "message": "NOT FOUND"})

        def do_POST(self):
            if self.path == "/api/s23/wake":
                mac = learn_mac()
                if not mac:
                    self._json(400, {
                        "ok": False,
                        "message": "NO MAC CACHED ON LENG — RUN 'spw AA:BB:CC:DD:EE:FF' ONCE",
                    })
                    return
                subprocess.run(["wakeonlan", "-i", BROADCAST_IP, mac], stdout=subprocess.DEVNULL)
                subprocess.run(["wakeonlan", mac], stdout=subprocess.DEVNULL)
                with lock:
                    state["wake_ts"] = time.time()
                    state["cache_ts"] = 0.0
                self._json(200, {"ok": True, "message": f"WOL SIGNAL DISPATCHED ({mac})"})
                return

            if self.path in ("/api/s23/sleep", "/api/s23/shutdown"):
                is_sleep = self.path.endswith("/sleep")
                target_cmd = "sudo -n systemctl --no-block suspend" if is_sleep else "sudo -n systemctl --no-block poweroff"
                label = "SUSPEND (S3)" if is_sleep else "POWEROFF (S5)"
                try:
                    res = ssh_cmd(target_cmd, timeout=4)
                    if res.returncode != 0:
                        err = (res.stderr or res.stdout or "SSH/SUDO ERROR").strip()
                        self._json(500, {"ok": False, "message": f"{label} FAILED: {err}"})
                        return
                except Exception as exc:
                    self._json(500, {"ok": False, "message": f"{label} ERROR: {exc}"})
                    return

                with lock:
                    state["wake_ts"] = 0.0
                    state["last_mode"] = "SUSPENDED" if is_sleep else "OFFLINE"
                    state["cache_ts"] = 0.0
                    state["cache_data"] = None
                self._json(200, {"ok": True, "message": f"S-23 {label} DIRECTIVE ACCEPTED"})
                return

            self._json(404, {"ok": False, "message": "UNKNOWN DIRECTIVE"})

    if __name__ == "__main__":
        os.makedirs(STATE_DIR, exist_ok=True)
        ThreadingHTTPServer(("127.0.0.1", 5679), Handler).serve_forever()
  '';
in
{
  systemd.services.sierpinski-control = {
    description = "S-23 Sierpinski Telemetry & Power Control API for Glance";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    path = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.iproute2
      pkgs.openssh
      pkgs.wakeonlan
    ];
    serviceConfig = {
      User = "lstr-261";
      Group = "users";
      Restart = "always";
      RestartSec = "3s";
      ExecStart = "${pkgs.python3}/bin/python3 ${s23Script}";
    };
  };
}
