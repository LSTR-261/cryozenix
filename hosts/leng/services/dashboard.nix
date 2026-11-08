{ pkgs, ... }: {
  services.glance = {
    enable = true;
    settings = { }; # Keep empty so NixOS doesn't generate its own config
  };

  systemd.services.glance = {
    serviceConfig = {
      ExecStart = [
        "" # Resets the default ExecStart from upstream NixOS module
        "${pkgs.glance}/bin/glance --config /srv/data/workspace/glance.yml"
      ];
      # Exposes the file directly inside the unit's mount namespace
      BindReadOnlyPaths = [ "/srv/data/workspace/glance.yml" ];
    };
  };

}
