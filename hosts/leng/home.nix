{ lib, config, ... }:
let
  links = {
    Music = "music";
    Downloads = "downloads";
    Documents = "documents";
    Shared = "shared";
    Audiobooks = "audiobooks";
    Workspace = "workspace";
    Movies = "movies";
    TV = "tv";
  };
in
{
  home.file = lib.mapAttrs (name: dir: {
    source = config.lib.file.mkOutOfStoreSymlink "/srv/data/${dir}";
  }) links;
  # stylix.autoEnable = false;
  home.stateVersion = "26.05";
}
