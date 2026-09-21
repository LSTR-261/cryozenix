{
  pkgs,
  hostName,
  ...
}:
{
  imports = [
    ./btrfs.nix
    # ./bluetooth.nix
  ];

  nixpkgs.config.allowUnfree = true;
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.loader.limine = {
    enable = true;
  };
  boot.plymouth.enable = true;
  networking = {
    networkmanager.enable = true;
    inherit hostName;
  };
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
