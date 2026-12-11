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
    # ../../modules/nixos/sierpinski-builder.nix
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

  # ── Audio & Security ───────────────────────────────────────
  security.rtkit.enable = true;

  # ── Services ───────────────────────────────────────────────
  services = {
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
    bazarr.enable = true;
    displayManager.noctalia-greeter = {
      enable = true;
      settings = {
        cursor.size = 24;
        keyboard.layout = "eu";
      };
    };
    flatpak.enable = true;
    gvfs.enable = true;
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
    tumbler.enable = true;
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
    localsend = {
      enable = true;
      openFirewall = true;
    };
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
    jellyfin-mpv-shim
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
