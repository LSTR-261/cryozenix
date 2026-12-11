{ lib, ... }:
lib.mkDefault {
  # home.sessionVariables = {
  #   NH_FLAKE = ".config/nixos-config";
  # };
  cryostylix = {
    enable = true;
    targets.gtk.enable = true;
    targets.qt.enable = true;
  };
  gtk.enable = true;
  qt.enable = true;
}
