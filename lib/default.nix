{ inputs }:
let
  inherit (inputs.nixpkgs) lib;
  inherit (inputs) self;
in
{
  loadHosts =
    hosts:
    builtins.mapAttrs (
      hostName: cfg:
      let
        system = cfg.system;
        users = cfg.users;
        specialArgs = {
          inherit inputs hostName users;
        }
        // cfg;
      in
      lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          "${self}/hosts/${hostName}/configuration.nix"
          "${self}/modules/nixos"
          inputs.disko.nixosModules.disko
          # inputs.stylix.nixosModules.stylix
          inputs.catppuccin.nixosModules.catppuccin
          inputs.home-manager.nixosModules.home-manager
          {
            imports = map (u: "${self}/users/${u}") users;
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "hmbk";
              extraSpecialArgs = specialArgs;
              users = lib.genAttrs users (userName: {
                _module.args.userName = userName;
                imports = [
                  "${self}/users/${userName}/home.nix"
                  "${self}/hosts/${hostName}/home.nix"
                  "${self}/modules/homeManager"
                  inputs.catppuccin.homeModules.catppuccin
                ];
                home.username = lib.mkDefault userName;
                home.homeDirectory = lib.mkDefault "/home/${userName}";
              });
            };
          }
        ];
      }
    ) hosts;
}
