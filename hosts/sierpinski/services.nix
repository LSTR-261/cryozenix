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

  # ── 2. AI / CUDA Stack (Tesla T4 16 GB + 128 GiB DDR4 ECC) ─────────────────
  services.ollama = {
    enable = true;
    package = pkgs.ollama-cuda;
    host = "0.0.0.0";
    port = 11434;
    environmentVariables = {
      # Unload models after 15m idle so T4 drops to P8 idle & allows auto-hibernate
      OLLAMA_KEEP_ALIVE = "15m";
      OLLAMA_FLASH_ATTENTION = "1";
    };
  };

  age.secrets.open-webui-oidc.file = ./secrets/open-webui-oidc.age;

  services.open-webui = {
    enable = true;
    host = "0.0.0.0";
    port = 8080;
    environmentFile = config.age.secrets.open-webui-oidc.path;
    environment = {
      ENABLE_OAUTH_SIGNUP = "true";
      OAUTH_MERGE_ACCOUNTS_BY_EMAIL = "true";
      OAUTH_PROVIDER_NAME = "Pocket ID";
      OLLAMA_API_BASE_URL = "http://127.0.0.1:11434";
      OPENID_PROVIDER_URL = "https://auth.lstr-261.eu/.well-known/openid-configuration";
      WEBUI_URL = "https://ai.lstr-261.eu";
    };
  };

  # ── 3. Automatic Idle-Hibernate & Post-Wake Grace Reset ────────────────────
  # Checks every 5m after a 20m boot/wake grace window; hibernates to NVMe (0W)
  # after 6 consecutive idle checks (~30m continuous idle). Hold awake via
  # Glance (`HOLD AWAKE`), `splock`, or `sphold <cmd>`.
  systemd.services.sierpinski-autoshutdown = {
    description = "Hibernate sierpinski automatically when continuously idle";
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
    };
    script = builtins.readFile ./scripts/autoshutdown.sh;
  };

  systemd.timers.sierpinski-autoshutdown = {
    description = "Periodic idle check for sierpinski auto-hibernate";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "20min";
      OnUnitActiveSec = "5min";
      AccuracySec = "30s";
    };
  };

  # Reset the 20m grace clock & idle counter and re-arm X550 WoL on every resume
  systemd.services.sierpinski-resume-reset = {
    description = "Reset S-23 idle counter & re-arm WoL after resume from sleep/hibernate";
    after = [
      "suspend.target"
      "hibernate.target"
      "hybrid-sleep.target"
      "suspend-then-hibernate.target"
    ];
    wantedBy = [
      "suspend.target"
      "hibernate.target"
      "hybrid-sleep.target"
      "suspend-then-hibernate.target"
    ];
    path = [
      pkgs.coreutils
      pkgs.ethtool
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      mkdir -p /run/sierpinski-autoshutdown
      chmod 0775 /run/sierpinski-autoshutdown
      chgrp wheel /run/sierpinski-autoshutdown || true
      echo "0" > /run/sierpinski-autoshutdown/idle_count
      date +%s > /run/sierpinski-autoshutdown/last_wake_ts

      for dev in /sys/class/net/en* /sys/class/net/eth*; do
        [ -e "$dev" ] || continue
        nic=$(basename "$dev")
        ethtool -s "$nic" wol g 2>/dev/null || true
      done
    '';
  };
}
