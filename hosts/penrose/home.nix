{ pkgs, inputs, ... }:
{
  imports = [
    inputs.zen-browser.homeModules.default
  ];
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
  programs.vesktop = {
    enable = true;
    vencord.useSystem = true;
  };
  home.stateVersion = "26.05";
}
