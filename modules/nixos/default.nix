{
  pkgs,
  lib,
  hostName,
  ...
}:
lib.mkMerge [
  (lib.mkDefault {
    nixpkgs.config.allowUnfree = true;

    nix = {
      settings.auto-optimise-store = true;
      gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 14d";
      };
    };

    boot.kernelPackages = pkgs.linuxPackages_latest;
    boot.loader.limine.enable = true;
    # boot.plymouth.enable = true;
    services.kmscon = {
      enable = true;
      config.hwaccel = true;
    };
    services.bootvine.enable = true;

    networking = {
      inherit hostName;
      networkmanager.enable = true;
    };

    time.timeZone = "Europe/Berlin";
    i18n.defaultLocale = "en_US.UTF-8";

    services.netbird.enable = true;
    services.openssh.enable = true;
    services.udisks2.enable = true;

    programs.nh = {
      enable = true;
      flake = ".config/nixos-config";
    };
    programs.nix-ld.enable = true;
    programs.dconf.enable = true;

    security = {
      polkit.enable = true;
      sudo.execWheelOnly = true;
    };

    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };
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
      git
      curl
      dnsutils
      pciutils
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
