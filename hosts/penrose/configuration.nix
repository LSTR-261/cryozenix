{
  pkgs,
  inputs,
  hostName,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    # inputs.mango.nixosModules.mango
    inputs.noctalia-greeter.nixosModules.default
  ];
  programs.nh.enable = true;
  programs.mango.enable = true;
  programs.mango.package = inputs.mango.packages.${pkgs.stdenv.hostPlatform.system}.mango;
  programs.noctalia-greeter = {
    enable = true;
    settings.keyboard.layout = "de";
  };
  nix.settings = {
    extra-substituters = [ "https://noctalia.cachix.org" ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };
  services.flatpak.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # jack.enable = true;
    # wireplumber.enable = true;
  };
  security.rtkit.enable = true;
  programs.localsend = {
    enable = true;
    openFirewall = true;
  };
  programs.steam.enable = true;
  programs.gamemode.enable = true;
  environment.systemPackages = with pkgs; [
    inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default
    helix
    ghostty
    krita
    signal-desktop
    btop
    obsidian
    nautilus
    mpv
  ];

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  system.stateVersion = "26.05";
}
