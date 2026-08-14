{ pkgs, ... }:
{
  programs.git = {
    enable = true;
    settings.user = {
      name = "lstr-261";
      email = "lstr-261@proton.me";
    };
  };
  home.packages = with pkgs; [
    prismlauncher
    musescore
  ];
}
