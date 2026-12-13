{
  pkgs,
  lib,
  config,
  ...
}:
let
  # Map subdomain -> upstream target for Caddy wildcard vhost (sorted)
  vhosts = {
    advent = "127.0.0.1:8099";
    ai = "sierpinski:8080";
    audio = "127.0.0.1:8000";
    bin = "127.0.0.1:9486";
    docs = "127.0.0.1:1221";
    files = "127.0.0.1:3923";
    git = "127.0.0.1:2598";
    glance = "127.0.0.1:5678";
    immich = "127.0.0.1:2283";
    jupyter = "127.0.0.1:8888";
    ollama = "sierpinski:11434";
    openhab = "10.200.4.25:8443";
    pdf = "127.0.0.1:8275";
    recipes = "127.0.0.1:9000";
    tv = "127.0.0.1:8096";
    vault = "127.0.0.1:8222";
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

  # ── Users, Groups & Directories ────────────────────────────
  users.groups.media.gid = 990;
  users.users = {
    audiobookshelf.extraGroups = [ "media" ];
    copyparty.extraGroups = [ "media" ];
    jellyfin.extraGroups = [
      "media"
      "render"
      "video"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /srv/data 0755 root root -"
    "d /srv/data/audiobooks 2775 lstr-261 media -"
    "d /srv/data/documents 0750 lstr-261 users -"
    "d /srv/data/downloads 2775 lstr-261 media -"
    "d /srv/data/forgejo-lfs 0750 forgejo forgejo -"
    "d /srv/data/immich 0750 immich immich -"
    "d /srv/data/movies 2775 lstr-261 media -"
    "d /srv/data/music 2775 lstr-261 media -"
    "d /srv/data/papra 0750 papra papra -"
    "d /srv/data/podcasts 2775 lstr-261 media -"
    "d /srv/data/shared 2775 lstr-261 media -"
    "d /srv/data/tv 2775 lstr-261 media -"
    "d /srv/data/workspace 0755 lstr-261 users -"
  ];

  # ── Secrets ────────────────────────────────────────────────
  age.secrets = {
    porkbun-env.file = ./secrets/porkbun-env.age;
    copyparty-pwd = {
      file = ./secrets/copyparty-pwd.age;
      owner = "copyparty";
      group = "copyparty";
    };
  };

  # ── Reverse Proxy (Caddy) ──────────────────────────────────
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
    virtualHosts."*.lstr-261.eu".extraConfig = ''
      # Only git.lstr-261.eu is reachable on leng's NetBird peer IP (Friends);
      # all other vhosts require arriving via LAN / Home-LAN (10.200.4.124) or localhost.
      @blocked_on_netbird_peer {
        not host git.lstr-261.eu
        not vars {http.request.local.host} 10.200.4.124 127.0.0.1 ::1
      }
      handle @blocked_on_netbird_peer {
        respond "Forbidden" 403
      }

    ''
    + lib.concatStringsSep "\n" (lib.mapAttrsToList mkProxyBlock vhosts)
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

  # ── Hosted Services (Alphabetical) ─────────────────────────
  services.audiobookshelf = {
    enable = true;
    host = "127.0.0.1";
    port = 8000;
  };

  services.copyparty = {
    enable = true;
    settings = {
      i = "127.0.0.1";
      p = [ 3923 ];
    };
    accounts.lstr-261.passwordFile = config.age.secrets.copyparty-pwd.path;
    volumes."/shared" = {
      path = "/srv/data/shared";
      access.A = [ "lstr-261" ];
    };
  };

  services.forgejo = {
    enable = true;
    package = pkgs.forgejo;
    lfs.enable = true;
    lfs.contentDir = "/srv/data/forgejo-lfs";
    settings.server = {
      HTTP_ADDR = "127.0.0.1";
      HTTP_PORT = 2598;
      DOMAIN = "git.lstr-261.eu";
      ROOT_URL = "https://git.lstr-261.eu/";
      START_SSH_SERVER = true;
      SSH_PORT = 22;
      SSH_LISTEN_PORT = 22;
      BUILTIN_SSH_SERVER_USER = "forgejo";
    };
  };
  systemd.services.forgejo.serviceConfig = {
    AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
    CapabilityBoundingSet = lib.mkForce [ "CAP_NET_BIND_SERVICE" ];
    PrivateUsers = lib.mkForce false;
  };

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

  services.jellyfin = {
    enable = true;
    # openFirewall = true;
    forceEncodingConfig = true;
    hardwareAcceleration = {
      enable = true;
      type = "vaapi";
      device = "/dev/dri/renderD128";
    };
    transcoding = {
      enableHardwareEncoding = true;
      hardwareDecodingCodecs = {
        h264 = true;
        hevc = true;
        hevc10bit = true;
        mpeg2 = true;
        vp9 = true;
      };
      hardwareEncodingCodecs = {
        hevc = true;
      };
    };
  };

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
        env = pkgs.python3.withPackages (
          pythonPackages: with pythonPackages; [
            ipykernel
            matplotlib
            numpy
            pandas
            scipy
          ]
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

  services.microbin = {
    enable = true;
    settings = {
      MICROBIN_BIND = "127.0.0.1";
      MICROBIN_PORT = 9486;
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

  services.stirling-pdf = {
    enable = true;
    environment = {
      INSTALL_BOOK_AND_ADVANCED_HTML_OPS = true;
      DISABLE_ADDITIONAL_FEATURES = false;
      SERVER_HOST = "127.0.0.1";
      SERVER_PORT = 8275;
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
}
