{
  pkgs,
  lib,
  config,
  ...
}:
let
  # Map subdomain -> upstream target for Caddy wildcard vhost
  vhosts = {
    glance = "127.0.0.1:5678";
    immich = "127.0.0.1:2283";
    vault = "127.0.0.1:8222";
    audio = "127.0.0.1:8000";
    music = "127.0.0.1:4533";
    git = "127.0.0.1:2598";
    bin = "127.0.0.1:9486";
    docs = "127.0.0.1:1221";
    pdf = "127.0.0.1:8275";
    recipes = "127.0.0.1:9080";
    tv = "127.0.0.1:8096";
    seerr = "127.0.0.1:5055";
    prowlarr = "127.0.0.1:9696";
    radarr = "127.0.0.1:7878";
    sonarr = "127.0.0.1:8989";
    nzb = "127.0.0.1:8282";
    files = "127.0.0.1:3923";
    jupyter = "127.0.0.1:8888";
    openhab = "10.200.4.25:8443";
    tasks = "127.0.0.1:3456";
    advent = "127.0.0.1:8099";
    ai = "10.200.4.198:8080";
    ollama = "10.200.4.198:11434";
  };

  mkProxyBlock = sub: target: ''
    @${sub} host ${sub}.lstr-261.eu
    handle @${sub} {
      reverse_proxy ${target}
    }
  '';
in
{
  imports = [ ./advent.nix ];
  users.groups.media.gid = 990;
  users.users =
    lib.genAttrs
      [
        "navidrome"
        "audiobookshelf"
        "copyparty"
        "jellyfin"
      ]
      (_: {
        extraGroups = [ "media" ];
      });

  systemd.tmpfiles.rules = [
    "d /srv/data 0755 root root -"
    "d /srv/data/music 2775 lstr-261 media -"
    "d /srv/data/downloads 2775 lstr-261 media -"
    "d /srv/data/shared 2775 lstr-261 media -"
    "d /srv/data/audiobooks 2775 lstr-261 media -"
    "d /srv/data/podcasts 2775 lstr-261 media -"
    "d /srv/data/movies 2775 lstr-261 media -"
    "d /srv/data/tv 2775 lstr-261 media -"
    "d /srv/data/documents 0750 lstr-261 users -"
    "d /srv/data/workspace 0755 lstr-261 users -"
    "d /srv/data/immich 0750 immich immich -"
    "d /srv/data/papra 0750 papra papra -"
    "d /srv/data/forgejo-lfs 0750 forgejo forgejo -"
    "d /var/lib/decypharr 0775 lstr-261 media -"
    "d /mnt/decypharr 0775 lstr-261 media -"
  ];
  age.secrets = {
    porkbun-env.file = ./secrets/porkbun-env.age;
    # vaultwarden-env.file = ./secrets/vaultwarden-env.age;
    copyparty-pwd = {
      file = ./secrets/copyparty-pwd.age;
      owner = "copyparty";
      group = "copyparty";
    };
  };

  services.caddy = {
    enable = true;
    package = pkgs.caddy.withPlugins {
      plugins = [ "github.com/caddy-dns/porkbun@v0.3.1" ];
      hash = "sha256-YwOZ6e/k4kHk1b88MOejEr0Oa610ogeGPZc0QJxfek8=";
    };
    globalConfig = ''
      acme_dns porkbun {
        api_key {env.PORKBUN_API_KEY}
        api_secret_key {env.PORKBUN_API_SECRET_KEY}
      }
    '';
    virtualHosts."*.lstr-261.eu".extraConfig =
      lib.concatStringsSep "\n" (lib.mapAttrsToList mkProxyBlock vhosts)
      + ''
        @typst host typst.lstr-261.eu
        handle @typst {
          reverse_proxy 127.0.0.1:23635 {
            header_up Host 127.0.0.1:23635
            header_up Origin http://127.0.0.1:23635
          }
        }
      '';
  };
  systemd.services.caddy.serviceConfig.EnvironmentFile = config.age.secrets.porkbun-env.path;

  services.glance = {
    enable = true;
    settings = { };
  };
  systemd.services.glance.serviceConfig = {
    ExecStart = [
      ""
      "${pkgs.glance}/bin/glance --config /srv/data/workspace/glance.yml"
    ];
    BindReadOnlyPaths = [ "/srv/data/workspace/glance.yml" ];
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

  services.vikunja = {
    enable = true;
    frontendScheme = "https";
    frontendHostname = "tasks.lstr-261.eu";
    # Defaults to SQLite; PostgreSQL can also be configured via settings
  };

  services.stirling-pdf = {
    enable = true;
    environment = {
      INSTALL_BOOK_AND_ADVANCED_HTML_OPS = true;
      DISABLE_ADDITIONAL_FEATURES = false;
      SERVER_HOST = "127.0.0.1";
      SERVER_PORT = 8275;
    };
  };

  services.microbin = {
    enable = true;
    settings.MICROBIN_BIND = "127.0.0.1";
    settings.MICROBIN_PORT = 9486;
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
  services.mealie = {
    enable = true;
    port = 9000;
    listenAddress = "127.0.0.1";
    settings = {
      BASE_URL = "https://recipes.lstr-261.eu";
      ALLOW_SIGNUP = "true";
      DB_ENGINE = "sqlite";
    };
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
