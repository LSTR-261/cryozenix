{
  pkgs,
  config,
  ...
}:
{
  imports = [
    ./dashboard.nix
  ];
  users.groups.media.gid = 990;
  users.users = {
    navidrome.extraGroups = [ "media" ];
    audiobookshelf.extraGroups = [ "media" ];
    copyparty.extraGroups = [ "media" ];
    jellyfin.extraGroups = [ "media" ];
    # aria2.extraGroups = ["media"];
  };
  systemd.tmpfiles.rules = [
    "d /srv/data 0755 root root -"
    # Shared user + service folders (2775 = rwxrwsr-x)
    "d /srv/data/music 2775 lstr-261 media -"
    "d /srv/data/downloads 2775 lstr-261 media -"
    "d /srv/data/shared 2775 lstr-261 media -"
    "d /srv/data/audiobooks 2775 lstr-261 media -"
    "d /srv/data/podcasts 2775 lstr-261 media -"
    "d /srv/data/movies 2775 lstr-261 media -"
    "d /srv/data/tv 2775 lstr-261 media -"

    # Personal study & documents folders on NVMe
    "d /srv/data/documents 0750 lstr-261 users -"
    "d /srv/data/workspace 0755 lstr-261 users -"

    # Strict single-service folders (keep isolated)
    "d /srv/data/immich 0750 immich immich -"
    "d /srv/data/papra 0750 papra papra -"
    "d /srv/data/forgejo-lfs 0750 forgejo forgejo -"

    # Arrr
    "d /var/lib/decypharr 0775 lstr-261 media -"
    "d /mnt/decypharr 0775 lstr-261 media -"
  ];
  services.caddy = {
    enable = true;
    package = pkgs.caddy.withPlugins {
      plugins = [ "github.com/caddy-dns/porkbun@v0.3.1" ];
      hash = "sha256-8DrezGjdIUq9tBvbK7UuVDeQPuzUdBsmIkI79YDCTOQ=";
    };
    globalConfig = ''
      acme_dns porkbun {
        api_key {env.PORKBUN_API_KEY}
        api_secret_key {env.PORKBUN_API_SECRET_KEY}
      }
    '';
    virtualHosts."*.lstr-261.eu".extraConfig = ''
      @glance host glance.lstr-261.eu
      handle @glance {
        reverse_proxy 127.0.0.1:5678
      }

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
        reverse_proxy 127.0.0.1:2598
      }

      @papra host docs.lstr-261.eu
      handle @papra {
        reverse_proxy 127.0.0.1:1221
      }

      @jellyfin host tv.lstr-261.eu
      handle @jellyfin {
        reverse_proxy 127.0.0.1:8096
      }

      @seerr host seerr.lstr-261.eu
      handle @seerr {
        reverse_proxy 127.0.0.1:5055
      }

      @prowlarr host prowlarr.lstr-261.eu
      handle @prowlarr {
        reverse_proxy 127.0.0.1:9696
      }

      @radarr host radarr.lstr-261.eu
      handle @radarr {
        reverse_proxy 127.0.0.1:7878
      }

      @sonarr host sonarr.lstr-261.eu
      handle @sonarr {
        reverse_proxy 127.0.0.1:8989
      }

      @decypharr host nzb.lstr-261.eu
      handle @decypharr {
        reverse_proxy 127.0.0.1:8282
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
        reverse_proxy 127.0.0.1:23635 {
          header_up Host 127.0.0.1:23635
          header_up Origin http://127.0.0.1:23635
        }
      }
          
      @openhab host openhab.lstr-261.eu
      handle @openhab {
        reverse_proxy 10.200.4.25:8443
      }
    '';
  };
  systemd.services.caddy.serviceConfig.EnvironmentFile = config.age.secrets.porkbun-env.path;
  age.secrets = {
    porkbun-env.file = ../secrets/porkbun-env.age;
    copyparty-pwd = {
      file = ../secrets/copyparty-pwd.age;
      owner = "copyparty";
      group = "copyparty";
    };
  };
  services.immich = {
    enable = true;
    host = "127.0.0.1";
    port = 2283;
    user = "immich";
    mediaLocation = "/srv/data/immich";
  };
  services.audiobookshelf = {
    enable = true;
    host = "127.0.0.1";
    port = 8000;
  };
  services.navidrome = {
    enable = true;
    settings = {
      Address = "127.0.0.1";
      Port = 4533;
      MusicFolder = "/srv/data/music";
    };
  };
  services.vaultwarden = {
    enable = true;
    config = {
      DOMAIN = "https://vault.lstr-261.eu";
      ROCKET_ADDRESS = "127.0.0.1";
      ROCKET_PORT = 8222;
      SIGNUPS_ALLOWED = true;
      ROCKET_LOG = "critical";
    };
  };
  services.forgejo = {
    enable = true;
    package = pkgs.forgejo;
    lfs.enable = true;
    lfs.contentDir = "/srv/data/forgejo-lfs";
    settings = {
      server = {
        HTTP_ADDR = "127.0.0.1";
        HTTP_PORT = 2598;
        DOMAIN = "git.lstr-261.eu";
        ROOT_URL = "https://git.lstr-261.eu/";
      };
    };
  };
  services.papra = {
    enable = true;
    environment = {
      PORT = 1221;
      HOST = "127.0.0.1";
      STORAGE_LOCAL_ROOT_PATH = "/srv/data/papra";
      APP_BASE_URL = "https://docs.lstr-261.eu";
    };
  };
  systemd.services.papra.serviceConfig.ReadWritePaths = [ "/srv/data/papra" ];
  services.copyparty = {
    enable = true;
    settings = {
      i = "127.0.0.1";
      p = [ 3923 ];
      # hist = "/var/cache/copyparty";
    };
    accounts.lstr-261.passwordFile = config.age.secrets.copyparty-pwd.path;
    volumes."/shared" = {
      path = "/srv/data/shared";
      access = {
        A = [ "lstr-261" ];
      };
    };
  };
  services.jellyfin = {
    enable = true;
  };
  # services.seerr = {
  #   enable = true;
  #   port = 5055;
  # };
  # services.prowlarr = {
  #   enable = true;
  # };
  # services.radarr = {
  #   enable = true;
  #   group = "media";
  # };
  # services.sonarr = {
  #   enable = true;
  #   group = "media";
  # };
  # virtualisation.oci-containers = {
  #   backend = "podman";
  #   containers.decypharr = {
  #     image = "docker.io/cy01/blackhole:latest";
  #     autoStart = true;
  #     environment = {
  #       PUID = "1000"; # lstr-261 UID
  #       PGID = "990"; # media group GID
  #       UMASK = "002";
  #       TZ = "Europe/Berlin";
  #     };
  #     ports = [ "127.0.0.1:8282:8282" ];
  #     volumes = [
  #       "/var/lib/decypharr:/app"
  #       "/mnt/decypharr:/mnt/decypharr:rshared"
  #       "/srv/data:/srv/data"
  #     ];
  #     extraOptions = [
  #       "--device=/dev/fuse:/dev/fuse:rwm"
  #       "--cap-add=SYS_ADMIN"
  #       "--security-opt=apparmor:unconfined"
  #     ];
  #   };
  # };
  services.jupyter = {
    enable = true;
    ip = "127.0.0.1";
    port = 8888;
    user = "lstr-261";
    group = "users";
    notebookDir = "/srv/data/workspace/jupyter";
    notebookConfig = ''
      c.ServerApp.allow_remote_access = True
      c.ServerApp.allow_origin = 'https://jupyter.lstr-261.eu'
    '';
    password = "argon2:$argon2id$v=19$m=10240,t=10,p=8$1AuR/S4AiTFBfv2gA2e1EA$H1porwi8wNooRz+UsDpxA8Iknfcov/+F0LGXW0P/hR8";
    kernels.python3 =
      let
        env = (
          pkgs.python3.withPackages (
            pythonPackages: with pythonPackages; [
              ipykernel
              numpy
              scipy
              pandas
              matplotlib
            ]
          )
        );
      in
      {
        displayName = "Python 3 (Study)";
        argv = [
          "${env.interpreter}"
          "-m"
          "ipykernel_launcher"
          "-f"
          "{connection_file}"
        ];
        language = "python";
      };
  };
}
