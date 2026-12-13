{
  pkgs,
  lib,
  hostName,
  ...
}:
lib.mkMerge [
  (lib.mkDefault {
    # ── Nix & Nixpkgs ────────────────────────────────────────
    nixpkgs.config.allowUnfree = true;

    nix = {
      settings.auto-optimise-store = true;
      gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 14d";
      };
    };

    # ── Boot ─────────────────────────────────────────────────
    boot = {
      kernelPackages = pkgs.linuxPackages_latest;
      loader.limine.enable = true;
    };

    # ── Networking ───────────────────────────────────────────
    networking = {
      inherit hostName;
      networkmanager.enable = true;
    };

    # ── Core Services & Programs ─────────────────────────────
    services.openssh.enable = true;

    programs = {
      nh = {
        enable = true;
        flake = ".config/nixos-config";
      };
      nix-ld.enable = true;
      dconf.enable = true;
    };

    # ── Security & Hardware ──────────────────────────────────
    security = {
      polkit.enable = true;
      sudo.execWheelOnly = true;
    };

    hardware.graphics.enable = true;

    system.stateVersion = "26.05";
  })

  # Keep list options outside mkDefault so per-host lists merge instead of replacing these
  {
    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      extra-substituters = [ "https://cache.nixos-cuda.org" ];
      extra-trusted-public-keys = [
        "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
      ];
    };

    environment.systemPackages = with pkgs; [
      bat
      curl
      dnsutils
      git
      pciutils
      tldr
    ];
  }

  (lib.mkIf (hostName != "leng") {
    networking.hosts."10.200.4.124" = [ "leng" ];
    programs.ssh.extraConfig = ''
      Host leng 10.200.4.124 leng.netbird.cloud 100.103.81.138
        Port 2222
    '';
  })

  # Fast LAN resolution & fail-fast SSH timeout for sierpinski (frequently powered off)
  (lib.mkIf (hostName != "sierpinski") {
    networking.hosts."10.200.4.161" = [ "sierpinski" ];
    programs.ssh.extraConfig = ''
      Host sierpinski 10.200.4.161
        HostName 10.200.4.161
        ConnectTimeout 2
        ConnectionAttempts 1
        StrictHostKeyChecking accept-new
        ServerAliveInterval 15
        ServerAliveCountMax 3
    '';
  })
]
