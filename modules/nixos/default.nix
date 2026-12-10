{
  pkgs,
  lib,
  hostName,
  ...
}:
{
  nixpkgs.config.allowUnfree = true;

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
      extra-substituters = [ "https://cache.nixos-cuda.org" ];
      extra-trusted-public-keys = [
        "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
      ];
    };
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

  programs.nh.enable = true;
  programs.nh.flake = ".config/nixos-config";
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

  environment.systemPackages = with pkgs; [
    git
    curl
    dnsutils
    pciutils
  ];
}
