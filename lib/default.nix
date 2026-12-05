{ inputs }:
let
  inherit (inputs.nixpkgs) lib;
  inherit (inputs) self;

  catppuccinFlavors = [
    "latte"
    "frappe"
    "macchiato"
    "mocha"
  ];

  mkTheme =
    slug:
    let
      file = lib.findFirst builtins.pathExists (throw "Unknown tinted-theming scheme: ${slug}") [
        "${inputs.tinted-schemes}/base16/${slug}.yaml"
        "${inputs.tinted-schemes}/base24/${slug}.yaml"
      ];
      lines = lib.splitString "\n" (builtins.readFile file);

      colors = lib.pipe lines [
        (map (builtins.match ''[[:space:]]*(base[0-9A-Fa-f]{2}):[[:space:]]*"?#?([0-9A-Fa-f]{6})"?.*''))
        (builtins.filter (m: m != null))
        (map (m: lib.nameValuePair (builtins.elemAt m 0) (builtins.elemAt m 1)))
        builtins.listToAttrs
      ];

      variant = lib.pipe lines [
        (map (builtins.match ''[[:space:]]*variant:[[:space:]]*"?(dark|light)"?.*''))
        (builtins.filter (m: m != null))
        (m: if m == [ ] then "dark" else builtins.elemAt (builtins.head m) 0)
      ];

      flavor = lib.removePrefix "catppuccin-" slug;
    in
    {
      inherit slug variant colors;
      withHashtag = builtins.mapAttrs (_: hex: "#${hex}") colors;
      catppuccinFlavor =
        if lib.hasPrefix "catppuccin-" slug && lib.elem flavor catppuccinFlavors then flavor else null;
    };
in
{
  inherit mkTheme;

  loadHosts =
    hosts:
    builtins.mapAttrs (
      hostName: cfg:
      let
        inherit (cfg) system users;
        theme = lib.optionalAttrs (cfg ? theme) (mkTheme cfg.theme);
        flavor = theme.catppuccinFlavor or null;

        catppuccinModule = lib.optionalAttrs (flavor != null) {
          catppuccin = {
            enable = lib.mkDefault true;
            flavor = lib.mkDefault flavor;
            accent = lib.mkDefault (cfg.accent or "mauve");
          };
        };

        specialArgs = cfg // {
          inherit
            inputs
            hostName
            users
            theme
            ;
        };
      in
      lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          "${self}/hosts/${hostName}/configuration.nix"
          "${self}/modules/nixos"
          inputs.disko.nixosModules.disko
          inputs.catppuccin.nixosModules.catppuccin
          catppuccinModule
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
                  catppuccinModule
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
