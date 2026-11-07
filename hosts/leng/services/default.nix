{ pkgs, config, ... }: {
  users.groups.media = {};
  users.users = {
    navidrome.extraGroups = ["media"];
    audiobookshelf.extraGroups = ["media"];
    copyparty.extraGroups = ["media"];
    aria2.extraGroups = ["media"];
  };
  systemd.tmpfiles.rules = [
      "d /srv/data 0755 root root -"
      # Shared user + service folders (2775 = rwxrwsr-x)
      "d /srv/data/music 2775 lstr-261 media -"
      "d /srv/data/downloads 2775 lstr-261 media -"
      "d /srv/data/shared 2775 lstr-261 media -"
      "d /srv/data/audiobooks 2775 lstr-261 media -"
      "d /srv/data/podcasts 2775 lstr-261 media -"

      # Personal study & documents folders on NVMe
      "d /srv/data/documents 0750 lstr-261 users -"
      "d /srv/data/workspace 0750 lstr-261 users -"

      # Strict single-service folders (keep isolated)
      "d /srv/data/immich 0750 immich immich -"
      "d /srv/data/papra 0750 papra papra -"
      "d /srv/data/forgejo-lfs 0750 forgejo forgejo -"
      "d /srv/data/jupyter 0750 jupyter jupyter -"
    ];
  services.caddy = {
    enable = true;
    package = pkgs.caddy.withPlugins {
      plugins = [ "github.com/caddy-dns/porkbun@v0.3.1" ];
      hash = "sha256-ayBJpLRQtQ7YmTLhMM63ECmvPcQwOPWe6VSCCotPbnA=";
    };
    globalConfig = ''
      acme_dns porkbun {
        api_key {env.PORKBUN_API_KEY}
        api_secret_key {env.PORKBUN_API_SECRET_KEY}
      }
    '';
    virtualHosts."*.lstr-261.eu".extraConfig = ''
      @immich host immich.lstr-261.eu
      handle @immich {
        reverse_proxy 127.0.0.1:2283
      }

      @vault host vault.lstr-261.eu
      handle @vault {
        reverse_proxy 127.0.0.1:8222
      }

      @audio host audio.lstr-261.eu
      handle @audio {
        reverse_proxy 127.0.0.1:8000
      }

      @music host music.lstr-261.eu
      handle @music {
        reverse_proxy 127.0.0.1:4533
      }

      @git host git.lstr-261.eu
      handle @git {
        reverse_proxy 127.0.0.1:3000
      }

      @papra host papra.lstr-261.eu
      handle @papra {
        reverse_proxy 127.0.0.1:1221
      }

      @files host files.lstr-261.eu
      handle @files {
        reverse_proxy 127.0.0.1:3923
      }

      @jupyter host jupyter.lstr-261.eu
      handle @jupyter {
        reverse_proxy 127.0.0.1:8888
      }

      @typst host typst.lstr-261.eu
      handle @typst {
        reverse_proxy 127.0.0.1:23635
      }

      @openhab host openhab.lstr-261.eu
      handle @openhab {
        reverse_proxy 10.200.4.25:8080
      }
    '';
  };
  systemd.services.caddy.serviceConfig.EnvironmentFile = config.age.secrets.porkbun-env.path;
  services.navidrome = {
    enable = true;
    settings = {
      Address = "127.0.0.1";
      Port = 4533;
    };
  };
}
