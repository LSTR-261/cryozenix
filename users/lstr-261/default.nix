{ pkgs, ... }:
{
  users.users.lstr-261 = {
    isNormalUser = true;
    description = "Philipp";
    extraGroups = [
      "wheel"
      "networkmanager"
      "input"
      "uinput"
      "video"
      "audio"
      "storage"
      "i2c"

      "dialout"
      "uucp"
      "plugdev"
    ];
    shell = pkgs.fish;
  };
  programs.fish.enable = true;
}
