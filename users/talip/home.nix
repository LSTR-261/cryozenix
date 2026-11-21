{
  pkgs,
  ...
}:
{
  programs = {
    antigravity-cli.enable = true;
    git = {
      enable = true;
      settings.user = {
        name = "MysteryFlush";
        email = "mysteryflush@gmail.com";
      };
    };
    fish = {
      enable = true;
      interactiveShellInit = "set fish_greeting";
      shellAbbrs = {
        rebuild = "nh os switch";
        update = "nix flake update";
        d = "sudo xh --pretty all -d";
        zzz = "sudo systemctl suspend";
      };
    };
  };
}
