{
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./disko.nix
    ./hardware.nix
    ../../modules/nixos/btrfs.nix
    ../../modules/nixos/desktop.nix
    ../../modules/nixos/netbird.nix
    inputs.artcraft.nixosModules.default
  ];

  # ── Theming & Fonts ────────────────────────────────────────
  cryostylix = {
    fonts = {
      serif = {
        package = pkgs.libertinus;
        name = "Libertinus Serif";
      };
      sansSerif = {
        package = pkgs.inter;
        name = "Inter";
      };
      monospace = {
        package = pkgs.maple-mono.NF;
        name = "Maple Mono NF";
      };
      emoji = {
        package = pkgs.noto-fonts-color-emoji;
        name = "Noto Color Emoji";
      };
      sizes = {
        applications = 11;
        terminal = 12;
      };
    };

    cursors = {
      package = pkgs.capitaine-cursors-themed;
      name = "Capitaine Cursors (Gruvbox)";
      size = 24;
    };

    icons = {
      package = pkgs.morewaita-icon-theme;
      name = "MoreWaita";
    };
  };

  # ── Networking ───────────────────────────────────────────
  # Use leng's AdGuard Home (10.200.4.124) instead of Fritz!Box DHCP DNS (10.200.4.7)
  networking.networkmanager.connectionConfig = {
    "ipv4.ignore-auto-dns" = true;
    "ipv4.dns" = "10.200.4.124";
    "ipv6.ignore-auto-dns" = true;
  };

  # ── Display Manager ────────────────────────────────────────
  services.displayManager.noctalia-greeter = {
    enable = true;
    settings = {
      cursor.size = 24;
      keyboard.layout = "eu";
    };
  };

  # ── Programs ───────────────────────────────────────────────
  programs = {
    artcraft = {
      enable = true;
      apps = [
        "cadcraft"
        "deckcraft"
        "filmcraft"
        "gridcraft"
        "lightcraft"
        "pdfcraft"
        "photocraft"
        "soundcraft"
        "vectorcraft"
        "wordcraft"
      ];
    };
    gamemode.enable = true;
    moonlight-qt.enable = true;
    niri.enable = true;
    noctalia.enable = true;
    steam.enable = true;
    virt-manager.enable = true;
    xwayland.enable = true;
  };

  # ── Packages ───────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    adwaita-icon-theme
    adwaita-icon-theme-legacy
    bazaar
    btop-cuda
    cabextract
    cine
    clang-tools
    dotnet-runtime
    dotnet-sdk
    ffmpegthumbnailer
    file-roller
    glfw
    hicolor-icon-theme
    krita
    loupe
    nautilus
    nautilus-python
    obsidian
    papers
    platformio
    signal-desktop
    sushi
    warehouse
    webp-pixbuf-loader
    wineWow64Packages.stable
    winetricks
    xwayland-satellite
  ];
}
