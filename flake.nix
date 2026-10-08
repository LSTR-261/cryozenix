{
  description = "Minimal NixOS Configuration";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    stylix.url = "github:nix-community/stylix";
    stylix.inputs.nixpkgs.follows = "nixpkgs";
    zen-browser.url = "github:0xc000022070/zen-browser-flake";
    zen-browser.inputs.nixpkgs.follows = "nixpkgs";
    lightcraft.url = "github:storytold/lightcraft";
    lightcraft.inputs.nixpkgs.follows = "nixpkgs";
  };
  outputs =
    { ... }@inputs:
    let
      uLib = import ./lib { inherit inputs systems; };
      systems = [ "x86_64-linux" ];
    in
    {
      nixosConfigurations = uLib.loadHosts {
        penrose = {
          users = [ "lstr-261" ];
          system = "x86_64-linux";
        };
      };
    };
}
