{ inputs }:
let
  inherit (inputs.nixpkgs) lib;
  inherit (inputs) self;

  myLib = {
    # Map { LinkName = "subdir"; } -> home.file out-of-store symlinks under baseDir
    mkDataLinks =
      config: baseDir: links:
      lib.mapAttrs (
        _: dir: {
          source = config.lib.file.mkOutOfStoreSymlink (
            if dir == "" then baseDir else "${baseDir}/${dir}"
          );
        }
      ) links;
  };
in
{
  inherit myLib;

  loadHosts =
    hosts:
    builtins.mapAttrs (
      hostName: cfg:
      let
        inherit (cfg) system users;
        isHeadless = cfg.headless or false;
        specialArgs = {
          inherit
            inputs
            hostName
            users
            myLib
            ;
        }
        // cfg;
      in
      lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          "${self}/hosts/${hostName}/configuration.nix"
          "${self}/modules/nixos"
          inputs.disko.nixosModules.disko
          inputs.cryostylix.nixosModules.default
          inputs.home-manager.nixosModules.home-manager
          (lib.mkIf (cfg ? theme) {
            cryostylix = {
              enable = lib.mkDefault true;
              scheme = lib.mkDefault cfg.theme;
            };
          })
          {
            imports = map (
              u:
              let
                userFile = "${self}/users/${u}/user.nix";
              in
              if builtins.pathExists userFile then userFile else "${self}/users/${u}"
            ) users;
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
                  (lib.mkIf isHeadless {
                    cryostylix.targets = {
                      gtk.enable = false;
                      qt.enable = false;
                    };
                    gtk.enable = false;
                    qt.enable = false;
                  })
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
