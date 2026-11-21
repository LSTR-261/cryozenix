{ pkgs, ... }: {
  users.users.talip = {
    isNormalUser = true;
    description = "MysteryFlush";
    extraGroups = [
      "wheel"
      "networkmanager"
      "input"
      "uinput"
      "video"
      "audio"
      "storage"
    ];
    shell = pkgs.fish;
  };
  programs.fish.enable = true;
}
