{ pkgs, ... }:
{
  imports = [
    ./disko.nix
    ./hardware-configuration.nix
{{EXTRA_IMPORTS}}  ];

  time.timeZone = "{{TIMEZONE}}";
  i18n.defaultLocale = "{{LOCALE}}";
  services.xserver.xkb.layout = "{{KB_LAYOUT}}";
  console.useXkbConfig = true;

{{BOOT_CONFIG}}{{SWAP_CONFIG}}{{FONT_CONFIG}}{{DESKTOP_CONFIG}}{{NIXOS_MODULES}}  environment.systemPackages = with pkgs; [
{{SYSTEM_PACKAGES}}  ];

  system.stateVersion = "26.05";
}
