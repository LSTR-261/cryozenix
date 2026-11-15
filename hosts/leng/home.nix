{ pkgs, config, ... }: {
  home.packages = with pkgs; [
    typst
    tinymist
    typstyle
    nixd
    alejandra
    nixfmt
  ];
  home.stateVersion = "26.05";
  home.file = {
    "Music".source = config.lib.file.mkOutOfStoreSymlink "/srv/data/music";
    "Downloads".source = config.lib.file.mkOutOfStoreSymlink "/srv/data/downloads";
    "Documents".source = config.lib.file.mkOutOfStoreSymlink "/srv/data/documents";
    "Shared".source = config.lib.file.mkOutOfStoreSymlink "/srv/data/shared";
    "Audiobooks".source = config.lib.file.mkOutOfStoreSymlink "/srv/data/audiobooks";
    "Workspace".source = config.lib.file.mkOutOfStoreSymlink "/srv/data/workspace";
    "Movies".source = config.lib.file.mkOutOfStoreSymlink "/srv/data/movies";
    "TV".source = config.lib.file.mkOutOfStoreSymlink "/srv/data/tv";
  };
  stylix.autoEnable = false;
  stylix.targets = {
    fish.enable = true;
    bat.enable = true;
    btop.enable = true;
    helix.enable = true;
    lazygit.enable = true;
    yazi.enable = true;
    zellij.enable = true;
  };
  programs.helix = {
    enable = true;
    defaultEditor = true;
    settings = {
      editor = {
        line-number = "relative";
        mouse = true;
        lsp.display-inlay-hints = true;
      };
    };
    languages = {
      language-server.tinymist = {
        command = "${pkgs.tinymist}/bin/tinymist";
        config = {
          # exportPdf = "onSave";
          # formatterMode = "typstyle";
          preview = {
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
      language-server.nixd.command = "${pkgs.nixd}/bin/nixd";
      language = [
        {
          name = "typst";
          language-servers = [ "tinymist" ];
          formatter.command = "${pkgs.typstyle}/bin/typstyle";
          auto-format = true;
        }
        {
          name = "nix";
          language-servers = [ "nixd" ];
          formatter.command = "${pkgs.nixfmt}/bin/nixfmt";
          auto-format = true;
        }
      ];
    };
  };
}
