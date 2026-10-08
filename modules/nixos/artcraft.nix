{ inputs, pkgs, ... }: {
  nixpkgs.overlays = with inputs; [
    lightcraft.overlays.default
  ];

  environment.systemPackages = with pkgs; [
    lightcraft
  ];
}
