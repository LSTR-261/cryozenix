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
  networking = {
    networkmanager.enable = true;
    inherit hostName;
  };
  hardware.graphics.enable = true;
  environment.systemPackages = with pkgs; [
    git
    curl
  ];
}
