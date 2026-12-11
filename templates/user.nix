{ pkgs, ... }:
{
  users.users.{{USERNAME}} = {
    isNormalUser = true;
    description = "{{USERNAME}}";
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
    shell = pkgs.{{USER_SHELL}};
  };

{{SHELL_ENABLE}}}
