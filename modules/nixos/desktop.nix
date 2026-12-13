{ lib, ... }:
lib.mkDefault {
  hardware.graphics.enable32Bit = true;

  programs = {
    dconf.enable = true;
    localsend = {
      enable = true;
      openFirewall = true;
    };
  };

  security.rtkit.enable = true;

  services = {
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
    bootvine.enable = true;
    flatpak.enable = true;
    gvfs.enable = true;
    kmscon = {
      enable = true;
      config.hwaccel = true;
    };
    pipewire = {
      enable = true;
      alsa = {
        enable = true;
        support32Bit = true;
      };
      pulse.enable = true;
    };
    tumbler.enable = true;
    udisks2.enable = true;
  };
}
