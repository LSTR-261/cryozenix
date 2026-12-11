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

    # ── Boot & Console ───────────────────────────────────────
    boot = {
      kernelPackages = pkgs.linuxPackages_latest;
      loader.limine.enable = true;
      # plymouth.enable = true;
    };

    services.bootvine.enable = true;
    services.kmscon = {
      enable = true;
      config.hwaccel = true;
    };

    # ── Networking ───────────────────────────────────────────
    networking = {
      inherit hostName;
      networkmanager.enable = true;
    };

    # ── Core Services & Programs ─────────────────────────────
    services.netbird.enable = true;
    services.openssh.enable = true;
    services.udisks2.enable = true;

    programs = {
      dconf.enable = true;
      nh = {
        enable = true;
        flake = ".config/nixos-config";
      };
      nix-ld.enable = true;
    };

    # ── Security & Hardware ──────────────────────────────────
    security = {
      polkit.enable = true;
      sudo.execWheelOnly = true;
    };

    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };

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

  # Fast LAN resolution & fail-fast SSH timeout for sierpinski (frequently powered off)
  (lib.mkIf (hostName != "sierpinski") {
    networking.hosts."10.200.4.198" = [ "sierpinski" ];
    programs.ssh.extraConfig = ''
      Host sierpinski 10.200.4.198
        HostName 10.200.4.198
        ConnectTimeout 2
        ConnectionAttempts 1
        StrictHostKeyChecking accept-new
        ServerAliveInterval 15
        ServerAliveCountMax 3
    '';
  })
]
