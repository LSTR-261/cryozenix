{ lib, ... }:
lib.mkDefault {
  services = {
    netbird = {
      enable = true;
      useRoutingFeatures = "client";
    };
    resolved.enable = true;
  };
}
