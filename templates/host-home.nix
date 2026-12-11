{ pkgs, ... }:
{
{{HEADLESS_CONFIG}}{{HM_MODULES}}  home.packages = with pkgs; [
{{HOME_PACKAGES}}  ];

  home.stateVersion = "26.05";
}
