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

    # DESKTOP
    zen-browser.url = "github:0xc000022070/zen-browser-flake";
    zen-browser.inputs.nixpkgs.follows = "nixpkgs";
    artcraft.url = "github:devitek/artcraft-nixos";
    artcraft.inputs.nixpkgs.follows = "nixpkgs";

    # SERVER
    agenix.url = "github:ryantm/agenix";
    agenix.inputs.nixpkgs.follows = "nixpkgs";
    copyparty.url = "github:9001/copyparty";
    copyparty.inputs.nixpkgs.follows = "nixpkgs";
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
        leng = {
          users = ["lstr-261"];
          system = "x86_64-linux";
        };
      };
    };
}
