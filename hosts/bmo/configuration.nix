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
  stylix.enable = true;
  stylix = {
    # base16Scheme = "${pkgs.base16-schemes}/share/themes/black-metal-bathory.yaml";
    image = ../../assets/wp.png;
    polarity = "dark";
    cursor = {
      package = pkgs.capitaine-cursors-themed;
      name = "capitaine-cursors-gruvbox";
      size = 24;
    };
    opacity = {
      terminal = 0.67;
    };
    icons = {
      enable = true;
      package = pkgs.morewaita-icon-theme;
      dark = "MoreWaita";
      light = "MoreWaita";
    };
    fonts = {
      monospace = {
        package = pkgs.nerd-fonts.jetbrains-mono;
        name = "JetBrainsMono Nerd Font";
      };
      sansSerif = {
        package = pkgs.inter;
        name = "Inter";
      };
      serif = {
        package = pkgs.newsreader;
        name = "Newsreader";
      };
    };
  };
  programs.nh.enable = true;
  services.displayManager.ly = {
    enable = true;
    settings = {
      animation = "gameoflife"; # doom (PSX DOOM FIRE), colormix, matrix
      bigclock = "en";
      bigclock_seconds = true;
      default_input = "password";
      lang = "de";
      numlock = "true";
      shell = "false";
    };
  };
  programs.niri.enable = true;
  programs.xwayland.enable = true;
  services.openssh.enable = true;
  services.flatpak.enable = true;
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
  };
  security.rtkit.enable = true;
  programs.localsend = {
    enable = true;
    openFirewall = true;
  };
  programs.nix-ld.enable = true;
  programs.steam.enable = true;
  programs.gamemode.enable = true;
  programs.noctalia.enable = true;
  programs.noctalia.recommendedServices.enable = true;
  programs.artcraft = {
    enable = true;
    apps = [
      "photocraft"
      "filmcraft"
      "lightcraft"
      "pdfcraft"
      "soundcraft"
      "wordcraft"
      "gridcraft"
      "deckcraft"
    ];
  };
  environment.systemPackages = with pkgs; [
    xwayland-satellite
    signal-desktop
    btop-rocm
    obsidian
    nautilus
    nautilus-python
    file-roller
    loupe
    # sushi
    # papers
    ffmpegthumbnailer
    webp-pixbuf-loader
    mpv
    brightnessctl
    glfw
    adwaita-icon-theme
    adwaita-icon-theme-legacy
    hicolor-icon-theme
  ];

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "de_DE.UTF-8";
  system.stateVersion = "26.05";
}
