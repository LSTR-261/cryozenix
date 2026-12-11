{ lib, ... }:
lib.mkDefault {
  cryostylix = {
    enable = true;
    targets = {
      gtk.enable = true;
      qt.enable = true;
    };
  };

  gtk.enable = true;
  qt.enable = true;

  home.stateVersion = "26.05";
}
