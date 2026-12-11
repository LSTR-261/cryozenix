{ config, myLib, ... }:
{
  home.file = myLib.mkDataLinks config "/srv/data" {
    Data = "";
    Models = "models";
    Renders = "renders";
    Shared = "shared";
    Workspace = "workspace";
  };
}
