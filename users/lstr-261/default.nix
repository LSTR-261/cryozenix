{ pkgs, lib, ... }:
{
  time.timeZone = lib.mkDefault "Europe/Berlin";
  i18n.defaultLocale = lib.mkDefault "en_US.UTF-8";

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
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDTlNjuqJk//PWn4XaR6CNBwrS/EnuTVk71Yotiprmvs lstr-261@penrose"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOqbyIryheVWwKe/TZ1TG1d+zp1HGzSHLLnfMnwKcjMR lstr-261@leng"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFZsgO8esokogGeEXrblWH0HtiTTjhobGpeN/2J4+58Z termux-EULR"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILvCzOHE06VyOQWJAfZ2iYAKLzOWAueW2D+oEyPcd+dF nix-on-droid@localhost"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKjKJIO7s9HZcSkjdeyvNIc8gZeopx7Q9ZhGQ55c0+Xb u0_a580@localhost"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKzn2vm44qGgYDqhDRevzurghKONqHdQxUwE0rYd1JHU leona-home@daven"
    ];
    shell = pkgs.fish;
  };
  programs.fish.enable = true;
}
