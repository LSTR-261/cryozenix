{
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    inputs.zen-browser.homeModules.default
  ];

  # ── Packages ───────────────────────────────────────────────
  home.packages = with pkgs; [
    cemu
    eden
    heroic
    musescore
    jellyfin-mpv-shim
    feishin
    osu-lazer-bin
    ryubing
    umu-launcher
    wineWow64Packages.staging
  ];

  # ── Programs ───────────────────────────────────────────────
  programs = {
    alacritty = {
      enable = true;
      settings.window = {
        dynamic_padding = true;
        opacity = 0.8;
      };
    };
    brave-origin.enable = true;
    opencode.enable = true;
    prismlauncher.enable = true;
    qutebrowser.enable = true;
    spotify-player.enable = true;
    superfile = {
      enable = true;
      settings.transparent_background = true;
    };
    vesktop = {
      enable = true;
      vencord.useSystem = true;
    };
    zed-editor = {
      enable = true;
      extensions = [
        "json"
        "nix"
        "toml"
        "typst"
        "vhdl"
      ];
      extraPackages = with pkgs; [
        ghdl
        nil
        nixd
        nixfmt
        svls
        tinymist
        typstyle
        verilator
      ];
      userSettings = {
        helix_mode = true;
      };
    };
    zen-browser = {
      enable = true;
      profiles.default.extensions.force = true;
      policies = {
        AutofillAddressEnabled = true;
        DisableAppUpdate = true;
        DisableFeedbackCommands = true;
        DisableFirefoxStudies = true;
        DisablePocket = true;
        DisableTelemetry = true;
        NoDefaultBookmarks = true;
        EnableTrackingProtection = {
          Value = true;
          Locked = true;
          Cryptomining = true;
          Fingerprinting = true;
        };
      };
    };
  };
}
