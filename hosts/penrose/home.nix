{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    inputs.zen-browser.homeModules.default
  ];
  home.packages = with pkgs; [
    # musescore
    eden
    ryubing
    cemu
    osu-lazer-bin
    heroic
    umu-launcher
    wineWow64Packages.staging
  ];
  programs.brave-origin.enable = true;
  # stylix.targets.zen-browser.profileNames = [ "default" ]; # or your zen profile name
  programs.zen-browser = {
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
  programs.zed-editor = {
    enable = true;
    extensions = [
      "nix"
      "toml"
      "json"
      "vhdl"
      "typst"
    ];
    extraPackages = with pkgs; [
      nixd
      nil
      nixfmt
      tinymist
      typstyle
      verilator
      svls
      ghdl
    ];
    userSettings = {
      helix_mode = true;
    };
  };
  programs.vesktop = {
    enable = true;
    vencord.useSystem = true;
  };
  programs.prismlauncher.enable = true;
  programs.spotify-player.enable = true;
  # stylix.targets.spotify-player.enable = false;
  programs.alacritty.enable = true;
  programs.alacritty = {
    settings = {
      window = {
        dynamic_padding = true;
      };
    };
  };
  programs.superfile.enable = true;
  programs.superfile.settings.transparent_background = true;
  home.stateVersion = "26.05";
}
