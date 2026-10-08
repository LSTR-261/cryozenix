{
  pkgs,
  inputs,
  hostName,
  config,
  ...
}:
{
  imports = [
    ./hardware.nix
    ./disko.nix
  ];
  stylix.enable = true;
  stylix = {
    # base16Scheme = "${pkgs.base16-schemes}/share/themes/black-metal-bathory.yaml";
    image = ../../wp.png;
    polarity = "dark";
    cursor = {
      name = "everforest-cursors";
      size = 32;
      package = pkgs.everforest-cursors;
    };
    opacity = {
      terminal = 0.67;
    };
    icons = {
      enable = true;
      dark = "Fluent";
      package = pkgs.fluent-icon-theme;
    };
    fonts = {
      monospace.name = "Maple Mono NF";
      monospace.package = pkgs.maple-mono.NF;
      serif = config.stylix.fonts.monospace;
      sansSerif = config.stylix.fonts.monospace;
      emoji = config.stylix.fonts.monospace;
    };
  };
  programs.nh.enable = true;
  services.displayManager.noctalia-greeter = {
    enable = true;
    settings = {
      cursor.size = 24;
      keyboard.layout = "eu";
    };
  };
  programs.niri.enable = true;
  programs.xwayland.enable = true;
  services.openssh.enable = true;
  services.flatpak.enable = true;
  services.gvfs.enable = true;
  services.udisks2.enable = true;
  # services.comfyui.enable = true;
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };
  services.tumbler.enable = true;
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
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
  services.udev.packages = with pkgs; [
    platformio-core.udev
    openocd
  ];
  programs.nix-ld.enable = true;
  programs.steam.enable = true;
  programs.gamemode.enable = true;
  programs.noctalia.enable = true;
  nixpkgs.overlays = [
    (final: prev: {
      krita =
        (import prev.path {
          inherit (prev) system;
          config = prev.config // {
            cudaSupport = false;
          };
        }).krita;
    })
  ];
  environment.systemPackages = with pkgs; [
    xwayland-satellite
    warehouse
    krita
    signal-desktop
    btop
    obsidian
    nautilus
    nautilus-python
    file-roller
    loupe
    sushi
    evince
    ffmpegthumbnailer
    webp-pixbuf-loader
    mpv
    glfw
    wineWow64Packages.stable
    winetricks
    cabextract
    platformio
    clang-tools
    solaar
    piper
    libratbag
  ];

  hardware.logitech.wireless.enable = true;
  services.ratbagd.enable = true;
  programs.solaar.enable = true;

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  system.stateVersion = "26.05";
}
