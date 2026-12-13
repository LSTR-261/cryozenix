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

  sierpinskiWake = pkgs.writeShellApplication {
    name = "sierpinski-wake";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.iproute2
      pkgs.gnugrep
      pkgs.gawk
      pkgs.wakeonlan
      pkgs.netcat
      pkgs.libnotify
      pkgs.openssh
    ];
    text = builtins.readFile ./scripts/sierpinski-wake.sh;
  };

  sierpinskiStatus = pkgs.writeShellApplication {
    name = "sierpinski-status";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.iproute2
      pkgs.gawk
      pkgs.netcat
      pkgs.openssh
    ];
    text = builtins.readFile ./scripts/sierpinski-status.sh;
  };

  sierpinskiHold = pkgs.writeShellApplication {
    name = "sierpinski-hold";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.openssh
    ];
    text = ''
      toggle_cmd='
        mkdir -p /run/sierpinski-autoshutdown
        if [[ -f /run/sierpinski-autoshutdown/hold_awake ]]; then
          rm -f /run/sierpinski-autoshutdown/hold_awake
          echo "sierpinski: HOLD RELEASED (30m auto-hibernate active)"
        else
          touch /run/sierpinski-autoshutdown/hold_awake
          echo 0 > /run/sierpinski-autoshutdown/idle_count
          echo "sierpinski: HOLD ENGAGED (auto-hibernate paused)"
        fi
      '
      if [[ "$(hostname)" == "sierpinski" ]]; then
        bash -c "$toggle_cmd"
      else
        ssh -o ConnectTimeout=3 lstr-261@10.200.4.161 "$toggle_cmd"
      fi
    '';
  };
in
{
  home.packages = with pkgs; [
    inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
    lean4
    sierpinskiWake
    sierpinskiStatus
    sierpinskiHold
  ];
  programs = {
    antigravity-cli.enable = true;
    atuin.enable = true;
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
    lazygit.enable = true;
    starship.enable = true;
    yazi.enable = true;
    zoxide.enable = true;
    fish = {
      enable = true;
      interactiveShellInit = "set fish_greeting";
      shellAbbrs = {
        rb = "nh os switch"; # Uses programs.nh.flake automatically
        c = "cd ~/.config/nixos-config";
        nfu = "nix flake update";
        nfc = "nix flake check";
        s = "agenix -e";
        u = "nix flake update nixpkgs home-manager";
        d = "sudo xh --pretty all -d";
        pc = "podman compose";
        v = "sudo virsh";
        zzz = "sudo systemctl suspend";

        # Sierpinski (S-23) burst compute server
        sp = "ssh sierpinski";
        spm = "mosh sierpinski";
        spw = "sierpinski-wake";
        sps = "sierpinski-status";
        splock = "sierpinski-hold";
        sptop = "ssh -t sierpinski btop";
        spgpu = "ssh sierpinski nvidia-smi";
        spsleep = "ssh sierpinski sudo systemctl --no-block suspend";
        sphib = "ssh sierpinski sudo systemctl --no-block hibernate";
        spoff = "ssh sierpinski sudo systemctl --no-block poweroff";
        spk = "ssh sierpinski sudo systemctl kexec";
        sprb = "sierpinski-wake; and nh os switch -H sierpinski --target-host lstr-261@sierpinski --build-host lstr-261@sierpinski";
        rbs = "sierpinski-wake; and nh os switch --build-host lstr-261@sierpinski";
        sphold = "systemd-inhibit --what=shutdown:sleep --why='Manual job'";
        sppush = "rsync -avhP ./ sierpinski:/srv/data/workspace/";
        sppull = "rsync -avhP sierpinski:/srv/data/renders/ ./";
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
}
