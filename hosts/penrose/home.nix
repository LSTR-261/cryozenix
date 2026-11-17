{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    inputs.zen-browser.homeModules.default
  ];
  home.packages = with pkgs; [
    # musescore
    eden
    ryubing
    cemu
    osu-lazer-bin
  ];
  # programs.brave-origin.enable = true;
  stylix.targets.zen-browser.profileNames = [ "default" ]; # or your zen profile name
  programs.zen-browser = {
    enable = true;
    profiles.default.extensions.force = true;
    policies = {
      AutofillAddressEnabled = true;
      DisableAppUpdate = true;
      DisableFeedbackCommands = true;
      DisableFirefoxStudies = true;
      DisablePocket = true;
      DisableTelemetry = true;
      NoDefaultBookmarks = true;
      EnableTrackingProtection = {
        Value = true;
        Locked = true;
        Cryptomining = true;
        Fingerprinting = true;
      };
    };
  };
  programs.antigravity-cli.enable = true;
  programs.zed-editor = {
    enable = true;
    extensions = [
      "nix"
      "toml"
      "json"
      "vhdl"
      "typst"
    ];
    extraPackages = with pkgs; [
      nixd
      nil
      nixfmt
      tinymist
      typstyle
      verilator
      svls
      ghdl
    ];
    userSettings = {
      helix_mode = true;
    };
  };
  programs.vesktop = {
    enable = true;
    vencord.useSystem = true;
  };
  programs.prismlauncher.enable = true;
  programs.spotify-player.enable = true;
  stylix.targets.spotify-player.enable = false;
  programs.alacritty.enable = true;
  programs.alacritty = {
    settings = {
      window = {
        dynamic_padding = true;
      };
    };
  };
  programs.superfile.enable = true;
  programs.superfile.settings.transparent_background = true;
  programs.helix = {
    enable = true;
    defaultEditor = true;

    # Language servers, formatters, and tools to install alongside Helix
    extraPackages = with pkgs; [
      nixd # Nix LSP
      nixfmt # Nix formatter
      statix # Nix linter & anti-pattern checker
      deadnix # Find dead Nix code
      glow # Terminal markdown renderer for popups
      ripgrep # Helix picker backend
      fd
    ];

    # Written to ~/.config/helix/config.toml
    settings = {
      editor = {
        line-number = "relative";
        mouse = true;
        cursorline = true;
        color-modes = true;
        bufferline = "multiple";

        whitespace.render = {
          space = "none";
          tab = "all";
          newline = "none";
        };
        whitespace.characters = {
          tab = "→";
        };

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
        # Quick file and buffer shortcuts
        space.w = ":w";
        space.q = ":q";
        space.x = ":x";
        "C-s" = ":w";

        space.t.s = ":sh statix check %{filename}";

        # Collapse selections on Escape like standard modal editing
        esc = [
          "collapse_selection"
          "keep_primary_selection"
        ];
      };
    };

    # Written to ~/.config/helix/languages.toml
    languages = {
      language = [
        {
          name = "nix";
          auto-format = true;
          formatter = {
            command = lib.getExe pkgs.nixfmt;
          };
          language-servers = [
            "nixd"
            "statix"
          ];
        }
      ];

      language-server.nixd = {
        command = lib.getExe pkgs.nixd;
        config = {
          nixd = {
            nixpkgs = {
              # Points nixd evaluation to system nixpkgs
              expr = "import <nixpkgs> { }";
            };
            formatting = {
              command = [ "${lib.getExe pkgs.nixfmt}" ];
            };
            options = {
              # Gives autocomplete for NixOS options
              nixos = {
                expr = ''(builtins.getFlake "${config.home.homeDirectory}/.config/nixos-config").nixosConfigurations."penrose".options'';
              };
              # Gives autocomplete for Home Manager options
              home-manager = {
                expr = ''(builtins.getFlake "${config.home.homeDirectory}/.config/nixos-config").nixosConfigurations."penrose".options.home-manager.users.type.getSubOptions []'';
              };
            };
          };
        };
      };
      language-server.statix = {
        command = lib.getExe pkgs.statix;
        args = [
          "check"
          "--stdin"
        ];
      };
    };
  };
  home.stateVersion = "26.05";
}
