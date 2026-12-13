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
      OLLAMA_CONTEXT_LENGTH = "32768";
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
    script = builtins.readFile ./scripts/autoshutdown.sh;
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
