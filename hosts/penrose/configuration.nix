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
    inputs.mango.nixosModules.mango
    inputs.noctalia-greeter.nixosModules.default
  ];
  stylix.enable = true;
  stylix = {
    # base16Scheme = "${pkgs.base16-schemes}/share/themes/black-metal-bathory.yaml";
    base16Scheme = {
      scheme = "Signalis";
      author = "LSTR-261";

      # Grayscale / Background ramp
      base00 = "101216"; # S-23 Abyss (Default Background)
      base01 = "181c22"; # Penrose Steel (Lighter Background)
      base02 = "242a34"; # Bulkhead Slate (Selection Background)
      base03 = "434c5e"; # Sierpinski Hull (Comments / Inactive)
      base04 = "7b889b"; # Nation Concrete (Statusline / Sub-text)
      base05 = "c8d0db"; # Elster Ivory (Default Foreground)
      base06 = "e2e8f0"; # Ariane Frost (Light Accent)
      base07 = "ffffff"; # Synchronicity White (Pure White)

      # Accents
      base08 = "c82333"; # Replika Crimson (Errors / Red)
      base09 = "d95738"; # Amber Hazard (Integers / Orange)
      base0A = "cf9f42"; # Memory Brass (Classes / Yellow)
      base0B = "3b8c6e"; # Leng Jade (Strings / Green)
      base0C = "4ea5a0"; # CRT Phosphor (Regex / Cyan)
      base0D = "4d6d9a"; # Eusan Steel (Functions / Blue)
      base0E = "8b5a7a"; # Bioresonance (Keywords / Magenta)
      base0F = "9e2b38"; # Falke Red (Deprecations / Dark Red)
    };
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
      dark = "MoreWaita";
      package = pkgs.morewaita-icon-theme;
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
  programs.niri.enable = true;
  programs.xwayland.enable = true;
  programs.noctalia-greeter = {
    enable = true;
    settings.keyboard.layout = "eu";
  };
  nix.settings = {
    extra-substituters = [ "https://noctalia.cachix.org" ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };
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
    prismlauncher
  ];

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  system.stateVersion = "26.05";
}
