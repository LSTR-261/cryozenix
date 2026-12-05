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
    ../../modules/nixos/btrfs.nix
    inputs.artcraft.nixosModules.default
  ];
  catppuccin = {
    enable = true;
    flavor = "mocha";
    accent = "mauve";
    cursors.enable = true;
  };
  /*
    stylix.enable = true;
    stylix = {
      base16Scheme = "${pkgs.base16-schemes}/share/themes/corduroy-dark.yaml";
      image = ../../assets/wp.png;
      polarity = "dark";
      cursor = {
        package = pkgs.capitaine-cursors-themed;
        name = "Capitaine Cursors (Gruvbox)";
        size = 24;
      };
      opacity = {
        # terminal = 0.67;
        terminal = 1.0;
      };
      icons = {
        enable = true;
        package = pkgs.morewaita-icon-theme;
        dark = "MoreWaita";
        light = "MoreWaita";
      };
      fonts = {
        monospace.name = "Maple Mono NF";
        monospace.package = pkgs.maple-mono.NF;
        serif = config.stylix.fonts.monospace;
        sansSerif = config.stylix.fonts.monospace;
        emoji = config.stylix.fonts.monospace;
      };
    };
  */
  programs.nh.enable = true;
  services.displayManager.noctalia-greeter = {
    enable = true;
    settings = {
      cursor.size = 24;
      keyboard.layout = "eu";
    };
  };
  programs.noctalia.enable = true;
  programs.niri.enable = true;
  programs.xwayland.enable = true;
  services.openssh.enable = true;
  services.flatpak.enable = true;
  services.bazarr.enable = true;
  services.gvfs.enable = true;
  services.udisks2.enable = true;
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
  programs.nix-ld.enable = true;
  programs.steam.enable = true;
  programs.gamemode.enable = true;
  programs.moonlight-qt.enable = true;
  programs.virt-manager.enable = true;
  programs.artcraft = {
    enable = true;
    apps = [
      "photocraft"
      "vectorcraft"
      "filmcraft"
      "lightcraft"
      "pdfcraft"
      "soundcraft"

      "wordcraft"
      "gridcraft"
      "deckcraft"

      "cadcraft"
    ];
  };
  environment.systemPackages = with pkgs; [
    xwayland-satellite
    warehouse
    bazaar
    krita
    signal-desktop
    btop-cuda
    obsidian
    nautilus
    nautilus-python
    file-roller
    loupe
    sushi
    papers
    ffmpegthumbnailer
    webp-pixbuf-loader
    mpv
    glfw
    wineWow64Packages.stable
    winetricks
    cabextract
    platformio
    clang-tools
    dotnet-sdk
    dotnet-runtime
    adwaita-icon-theme
    adwaita-icon-theme-legacy
    hicolor-icon-theme
  ];

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  system.stateVersion = "26.05";
}
