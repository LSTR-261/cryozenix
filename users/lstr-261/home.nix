{
  config,
  lib,
  pkgs,
  inputs,
  hostName,
  ...
}:
let
  flakePath = "${config.home.homeDirectory}/.config/nixos-config";
  flakeExpr = "(builtins.getFlake \"${flakePath}\").nixosConfigurations.${hostName}";
in
{
  home.packages = with pkgs; [
    lean4
  ];
  programs = {
    atuin.enable = true;
    zoxide.enable = true;
    yazi.enable = true;
    starship.enable = true;
    lazygit.enable = true;
    antigravity-cli.enable = true;

    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };

    git = {
      enable = true;
      settings.user = {
        name = "lstr-261";
        email = "lstr-261@proton.me";
      };
    };
    fish = {
      enable = true;
      interactiveShellInit = "set fish_greeting";
      shellAbbrs = {
        rb = "nh os switch"; # Uses programs.nh.flake automatically
        c = "cd ~/.config/nixos-config";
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
    helix = {
      enable = true;
      package = inputs.gj1118-helix.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultEditor = true;
      extraPackages = with pkgs; [
        nixd
        nixfmt
        statix
        deadnix
        tinymist
        typst
        typstyle
        glow
        ripgrep
        fd
      ];

      settings = {
        editor = {
          line-number = "relative";
          mouse = true;
          cursorline = true;
          color-modes = true;
          # bufferline = "multiple";
          cmdline = {
            style = "popup";
            show-icons = true;

          };
          whitespace.render = {
            space = "none";
            tab = "all";
            newline = "none";
          };
          whitespace.characters.tab = "→";
          cursor-shape = {
            insert = "bar";
            normal = "block";
            select = "underline";
          };
          indent-guides = {
            render = true;
            character = "▏";
            skip-levels = 1;
          };
          rulers = [
            80
            100
            120
          ];
          ruler-char = "┊";
          lsp = {
            display-messages = true;
            display-inlay-hints = true;
            auto-signature-help = true;
          };
          statusline = {
            left = [
              "mode"
              "spinner"
              "file-name"
              "read-only-indicator"
              "file-modification-indicator"
            ];
            center = [ "version-control" ];
            right = [
              "diagnostics"
              "selections"
              "position"
              "file-encoding"
              "file-type"
            ];
            separator = "│";
          };
        };
        keys.normal = {
          space.w = ":w";
          space.q = ":q";
          space.x = ":x";
          "C-s" = ":w";
          space.t.s = ":sh statix check %{filename}";
          esc = [
            "collapse_selection"
            "keep_primary_selection"
          ];
        };
      };

      languages = {
        language = [
          {
            name = "nix";
            auto-format = true;
            formatter.command = lib.getExe pkgs.nixfmt;
            language-servers = [
              "nixd"
              "statix"
            ];
          }
          {
            name = "typst";
            auto-format = true;
            formatter.command = lib.getExe pkgs.typstyle;
            language-servers = [ "tinymist" ];
          }
          {
            name = "lean";
            language-servers = [ "lean" ];
          }
        ];

        language-server = {
          nixd = {
            command = lib.getExe pkgs.nixd;
            config.nixd = {
              nixpkgs.expr = "import (builtins.getFlake \"${flakePath}\").inputs.nixpkgs { }";
              formatting.command = [ (lib.getExe pkgs.nixfmt) ];
              options = {
                nixos.expr = "${flakeExpr}.options";
                home-manager.expr = "${flakeExpr}.options.home-manager.users.type.getSubOptions []";
              };
            };
          };
          lean = {
            command = "lake";
            args = [ "serve" ];
          };
          statix = {
            command = lib.getExe pkgs.statix;
            args = [
              "check"
              "--stdin"
            ];
          };
          tinymist = {
            command = lib.getExe pkgs.tinymist;
            config.preview = {
              background = {
                enabled = true;
                args = [
                  "--data-plane-host=127.0.0.1:23635"
                  "--control-plane-host=127.0.0.1:23636"
                ];
              };
              refresh = "onType";
            };
          };
        };
      };
    };
  };
  /*
    stylix.targets = {
      starship.enable = false;
      fish.enable = true;
      bat.enable = true;
      btop.enable = true;
      helix.enable = true;
      lazygit.enable = true;
      yazi.enable = true;
    };
  */
}
