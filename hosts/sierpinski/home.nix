{ lib, config, ... }:
let
  links = {
    Data = "";
    Workspace = "workspace";
    Shared = "shared";
    Renders = "renders";
    Models = "models";
  };
in
{
  # Headless server: skip GTK/Qt desktop theming targets
  cryostylix.targets = {
    gtk.enable = false;
    qt.enable = false;
  };
  gtk.enable = false;
  qt.enable = false;

  home.file = lib.mapAttrs (_: dir: {
    source = config.lib.file.mkOutOfStoreSymlink (
      if dir == "" then "/srv/data" else "/srv/data/${dir}"
    );
  }) links;

  home.stateVersion = "26.05";
}
