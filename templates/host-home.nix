{ pkgs, ... }:
{
{{HM_MODULES}}  home.packages = with pkgs; [
{{HOME_PACKAGES}}  ];
}
