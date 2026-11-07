{pkgs, ...}:{
  home.packages = with pkgs; [
    typst
    tinymist
    typstyle
    nixd
    alejandra
    nixfmt
    agenix
  ];
  home.stateVersion = "26.05";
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
            exportPdf = "onSave";
            formatterMode = "typstyle";
            preview = {
              background = {
                enabled = true;
                args = [
                  "--data-plane-host=127.0.0.1:23635"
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
            formatter.command = "${pkgs.nixfmt-rfc-style}/bin/nixfmt";
            auto-format = true;
          }
        ];
      };
    };
}
