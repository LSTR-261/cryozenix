{
  pkgs,
  hostName,
  ...
}:
{
  nixpkgs.config.allowUnfree = true;
  # nixpkgs.config.cudaSupport = true;
  nix.settings = {
    extra-substituters = [
      "https://cache.nixos-cuda.org"
    ];
    extra-trusted-public-keys = [
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
  };

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.loader.limine = {
    enable = true;
  };
  boot.plymouth.enable = true;
  networking = {
    networkmanager.enable = true;
    inherit hostName;
  };
  services.netbird.enable = true;
  security = {
    polkit.enable = true;
    sudo.execWheelOnly = true;
  };
  hardware.graphics.enable = true;
  hardware.graphics.enable32Bit = true;
  environment.systemPackages = with pkgs; [
    git
    curl
  ];
}
