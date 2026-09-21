{ pkgs, ... }:
{
  programs.git = {
    enable = true;
    settings.user = {
      name = "lstr-261";
      email = "lstr-261@proton.me";
    };
  };
  programs.helix.enable = true;
  programs.prismlauncher.enable = true;
  home.packages = with pkgs; [
    musescore
  ];
}
