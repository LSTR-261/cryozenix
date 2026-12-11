{ config, myLib, ... }:
{
  home.file = myLib.mkDataLinks config "/srv/data" {
    Audiobooks = "audiobooks";
    Documents = "documents";
    Downloads = "downloads";
    Movies = "movies";
    Music = "music";
    Shared = "shared";
    TV = "tv";
    Workspace = "workspace";
  };
}
