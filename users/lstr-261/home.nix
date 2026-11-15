{ pkgs, ... }:
{
  programs.git = {
    enable = true;
    settings.user = {
      name = "lstr-261";
      email = "lstr-261@proton.me";
    };
  };
  programs.fish = {
    enable = true;
    interactiveShellInit = ''
      set fish_greeting # Disable greeting
    '';
    shellAbbrs = {
      rb = "nh os switch ~/.config/nixos-config";
      c = "cd ~/.config/nixos-config && hx .";
      nfu = "nix flake update";
      nfc = "nix flake check";
      s = "agenix -e";
      u = "nix flake update nixpkgs home-manager stylix";
      d = "sudo xh --pretty all -d";
      pc = "podman compose";
      v = "sudo virsh";
      zzz = "sudo systemctl suspend";
    };
  };
  programs.atuin.enable = true;
  programs.zoxide.enable = true;
  programs.helix.enable = true;
  programs.yazi.enable = true;
  programs.starship.enable = true;
  stylix.targets.starship.enable = false;
  programs.lazygit.enable = true;
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
  programs.antigravity-cli.enable = true;
}
