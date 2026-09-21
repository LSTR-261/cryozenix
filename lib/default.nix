{
  inputs,
  systems,
  ...
}:
let
  lib = inputs.nixpkgs.lib;
  inherit (inputs) self;
in
{
  forAllSystems = lib.genAttrs systems;

  loadHosts =
    hosts:
    builtins.mapAttrs (
      name: hostConfig:
      inputs.nixpkgs.lib.nixosSystem {
        system = hostConfig.system;
        specialArgs = {
          inherit inputs;
          hostName = name;
        }
        // hostConfig;
        modules = [
          "${self}/hosts/${name}/configuration.nix"
          "${self}/modules/nixos"
          {
            imports = lib.flatten (map (userName: "${self}/users/${userName}") hostConfig.users);
          }
          inputs.disko.nixosModules.disko
          inputs.stylix.nixosModules.stylix
          inputs.home-manager.nixosModules.home-manager
          {
            home-manager.users = lib.genAttrs hostConfig.users (userName: {
              _module.args.userName = userName;
              imports = [
                "${self}/hosts/${name}/home.nix"
                "${self}/users/${userName}/home.nix"
                "${self}/modules/homeManager"
              ];
              home.username = lib.mkDefault userName;
              home.homeDirectory = lib.mkDefault "/home/${userName}";
            });
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hmbk";
            home-manager.extraSpecialArgs = {
              inherit inputs;
            }
            // hostConfig;
          }
        ];
      }
    ) hosts;
}
