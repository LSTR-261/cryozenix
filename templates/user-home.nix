{ pkgs, ... }:
{
  home.packages = with pkgs; [
{{USER_PACKAGES}}  ];

  programs = {
    {{USER_SHELL}}.enable = true;
    git.enable = true;
  };
}
