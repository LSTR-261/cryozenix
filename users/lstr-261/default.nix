{ pkgs, ... }: {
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
      "podman"
      "libvirtd"
      "kvm"
      "media"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILvCzOHE06VyOQWJAfZ2iYAKLzOWAueW2D+oEyPcd+dF nix-on-droid@localhost"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDTlNjuqJk//PWn4XaR6CNBwrS/EnuTVk71Yotiprmvs lstr-261@penrose"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN97n4CUueRg49CjV4zskJkJ9H8TJzN16vNyfFlg+EP0 lstr-261@vineta"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFZsgO8esokogGeEXrblWH0HtiTTjhobGpeN/2J4+58Z termux-EULR"
    ];
    shell = pkgs.fish;
  };
  programs.fish.enable = true;
}
