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
    auth = "127.0.0.1:1411";
    bin = "127.0.0.1:9486";
    dns = "127.0.0.1:3000";
    files = "127.0.0.1:3923";
    git = "127.0.0.1:2598";
    immich = "127.0.0.1:2283";
    ollama = "sierpinski:11434";
    openhab = "10.200.4.25:8080";
    pdf = "127.0.0.1:8275";
    recipes = "127.0.0.1:9000";
    sso = "127.0.0.1:1412";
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
  imports = [
    ./advent.nix
    ./sierpinski-control.nix
  ];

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
    "d /srv/data/documents 0751 lstr-261 users -"
    "d /srv/data/documents/pdf 2770 lstr-261 media -"
    "d /srv/data/downloads 2775 lstr-261 media -"
    "d /srv/data/forgejo-lfs 0750 forgejo forgejo -"
    "d /srv/data/immich 0750 immich immich -"
    "d /srv/data/movies 2775 lstr-261 media -"
    "d /srv/data/music 2775 lstr-261 media -"
    "d /srv/data/podcasts 2775 lstr-261 media -"
    "d /srv/data/shared 2775 lstr-261 media -"
    "d /srv/data/tv 2775 lstr-261 media -"
    "d /srv/data/workspace 0755 lstr-261 users -"
  ];

  # ── Secrets ────────────────────────────────────────────────
  age.secrets = {
    porkbun-env.file = ./secrets/porkbun-env.age;
    pocket-id-key.file = ./secrets/pocket-id-key.age;
    forgejo-oidc-id.file = ./secrets/forgejo-oidc-id.age;
    forgejo-oidc-secret.file = ./secrets/forgejo-oidc-secret.age;
    immich-oidc-id.file = ./secrets/immich-oidc-id.age;
    immich-oidc-secret.file = ./secrets/immich-oidc-secret.age;
    mealie-oidc.file = ./secrets/mealie-oidc.age;
    stirling-pdf-oidc.file = ./secrets/stirling-pdf-oidc.age;
    tinyauth-oidc.file = ./secrets/tinyauth-oidc.age;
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
    virtualHosts."*.lstr-261.eu".extraConfig =
      lib.concatStringsSep "\n" (lib.mapAttrsToList mkProxyBlock vhosts)
      + ''
        @glance host glance.lstr-261.eu
        handle @glance {
          handle /api/s23/* {
            reverse_proxy 127.0.0.1:5679
          }
          handle {
            reverse_proxy 127.0.0.1:5678
          }
        }
        @jupyter host jupyter.lstr-261.eu
        handle @jupyter {
          forward_auth 127.0.0.1:1412 {
            uri /api/auth/caddy
            copy_headers Remote-User Remote-Name Remote-Email Remote-Groups
          }
          reverse_proxy 127.0.0.1:8888
        }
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
  services.adguardhome = {
    enable = true;
    host = "127.0.0.1";
    port = 3000;
    mutableSettings = false;
    settings = {
      dns = {
        bind_hosts = [
          "127.0.0.1"
          "10.200.4.124"
        ];
        port = 53;
        upstream_dns = [
          "tls://one.one.one.one"
          "tls://dns.quad9.net"
          "1.1.1.1"
          "9.9.9.9"
        ];
        bootstrap_dns = [
          "1.1.1.1"
          "9.9.9.9"
        ];
        ratelimit = 0;
        cache_size = 4194304;
        cache_optimistic = true;
      };
      filtering = {
        protection_enabled = true;
        filtering_enabled = true;
        rewrites = [
          {
            domain = "*.lstr-261.eu";
            answer = "10.200.4.124";
            enabled = true;
          }
        ];
      };
      filters = [
        {
          enabled = true;
          url = "https://adguardteam.github.io/HostlistsRegistry/assets/filter_1.txt";
          name = "AdGuard DNS filter";
          id = 1;
        }
        {
          enabled = true;
          url = "https://adguardteam.github.io/HostlistsRegistry/assets/filter_48.txt";
          name = "HaGeZi's Pro Blocklist";
          id = 2;
        }
      ];
    };
  };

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
    settings = {
      server = {
        HTTP_ADDR = "127.0.0.1";
        HTTP_PORT = 2598;
        DOMAIN = "git.lstr-261.eu";
        ROOT_URL = "https://git.lstr-261.eu/";
      };
      openid = {
        ENABLE_OPENID_SIGNIN = false;
        ENABLE_OPENID_SIGNUP = false;
      };
      oauth2_client = {
        ACCOUNT_LINKING = "auto";
        ENABLE_AUTO_REGISTRATION = true;
        OPENID_CONNECT_SCOPES = "email profile";
        USERNAME = "preferred_username";
      };
      service = {
        ALLOW_ONLY_EXTERNAL_REGISTRATION = true;
      };
    };
  };
  systemd.services.forgejo = {
    after = [
      "caddy.service"
      "pocket-id.service"
    ];
    wants = [
      "caddy.service"
      "pocket-id.service"
    ];
    serviceConfig.LoadCredential = [
      "OIDC_CLIENT_ID:${config.age.secrets.forgejo-oidc-id.path}"
      "OIDC_CLIENT_SECRET:${config.age.secrets.forgejo-oidc-secret.path}"
    ];
    preStart = lib.mkAfter ''
      oidc_id="$(<"$CREDENTIALS_DIRECTORY/OIDC_CLIENT_ID")"
      oidc_secret="$(<"$CREDENTIALS_DIRECTORY/OIDC_CLIENT_SECRET")"
      if [ -n "$oidc_id" ] && [ "$oidc_id" != "unconfigured" ]; then
        existing_id="$(forgejo admin auth list --vertical-bars | sed -nE 's/^[[:space:]]*([0-9]+)[[:space:]]*\|[[:space:]]*PocketID[[:space:]]*\|.*/\1/p' | head -n1)"
        if [ -n "$existing_id" ]; then
          forgejo admin auth update-oauth \
            --id "$existing_id" \
            --name "PocketID" \
            --provider "openidConnect" \
            --key "$oidc_id" \
            --secret "$oidc_secret" \
            --auto-discover-url "https://auth.lstr-261.eu/.well-known/openid-configuration" \
            --scopes "email" \
            --scopes "profile" \
            --skip-local-2fa || echo "warning: could not update PocketID OAuth source (will retry next start)"
        else
          forgejo admin auth add-oauth \
            --name "PocketID" \
            --provider "openidConnect" \
            --key "$oidc_id" \
            --secret "$oidc_secret" \
            --auto-discover-url "https://auth.lstr-261.eu/.well-known/openid-configuration" \
            --scopes "email" \
            --scopes "profile" \
            --skip-local-2fa || echo "warning: could not add PocketID OAuth source (will retry next start)"
        fi
      fi
    '';
  };

  services.glance = {
    enable = true;
    settings = { };
  };
  systemd.services.glance = {
    serviceConfig = {
      ProtectHome = lib.mkForce "tmpfs";
      BindReadOnlyPaths = [
        "/home/lstr-261/.config/nixos-config/hosts/leng:/etc/glance-host"
      ];
      ExecStart = [
        ""
        "${pkgs.glance}/bin/glance --config /etc/glance-host/glance.yml"
      ];
    };
  };

  services.immich = {
    enable = true;
    host = "127.0.0.1";
    port = 2283;
    user = "immich";
    mediaLocation = "/srv/data/immich";
    settings = {
      server.externalDomain = "https://immich.lstr-261.eu";
      oauth = {
        accountManagementUrl = "https://auth.lstr-261.eu/settings/account";
        autoLaunch = false;
        autoRegister = false;
        buttonText = "Login with Pocket ID";
        clientId._secret = config.age.secrets.immich-oidc-id.path;
        clientSecret._secret = config.age.secrets.immich-oidc-secret.path;
        enabled = true;
        issuerUrl = "https://auth.lstr-261.eu/.well-known/openid-configuration";
      };
    };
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
      c.ServerApp.token = ""
      c.IdentityProvider.token = ""
    '';
    password = "";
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
    credentialsFile = config.age.secrets.mealie-oidc.path;
    settings = {
      ALLOW_SIGNUP = "false";
      BASE_URL = "https://recipes.lstr-261.eu";
      DB_ENGINE = "sqlite";
      OIDC_AUTH_ENABLED = true;
      OIDC_CONFIGURATION_URL = "https://auth.lstr-261.eu/.well-known/openid-configuration";
      OIDC_PROVIDER_NAME = "Pocket ID";
      OIDC_SIGNUP_ENABLED = true;
    };
  };

  services.microbin = {
    enable = true;
    settings = {
      MICROBIN_BIND = "127.0.0.1";
      MICROBIN_PORT = 9486;
    };
  };

  services.pocket-id = {
    enable = true;
    credentials.ENCRYPTION_KEY = config.age.secrets.pocket-id-key.path;
    settings = {
      ANALYTICS_DISABLED = true;
      APP_URL = "https://auth.lstr-261.eu";
      HOST = "127.0.0.1";
      PORT = 1411;
      TRUST_PROXY = true;
    };
  };

  services.stirling-pdf = {
    enable = true;
    environmentFiles = [ config.age.secrets.stirling-pdf-oidc.path ];
    environment = {
      SERVER_HOST = "127.0.0.1";
      SERVER_PORT = "8275";
      SECURITY_ENABLELOGIN = "true";
      SECURITY_OAUTH2_AUTOCREATEUSER = "true";
      SECURITY_OAUTH2_ENABLED = "true";
      SECURITY_OAUTH2_ISSUER = "https://auth.lstr-261.eu";
      SECURITY_OAUTH2_PROVIDER = "pocket-id";
      SECURITY_OAUTH2_REDIRECTBASEURL = "https://pdf.lstr-261.eu";
      SECURITY_OAUTH2_SCOPES = "openid, profile, email";
      SECURITY_OAUTH2_USEASUSERNAME = "preferred_username";
      STORAGE_ENABLED = "true";
      STORAGE_PROVIDER = "local";
      STORAGE_LOCAL_BASEPATH = "/srv/data/documents/pdf";
      SYSTEM_DEFAULTLOCALE = "en-US";
      SYSTEM_FILEUPLOADLIMIT = "2GB";
      TESSDATA_PREFIX = "${
        pkgs.tesseract.override {
          enableLanguages = [
            "eng"
            "deu"
          ];
        }
      }/share/tessdata";
    };
  };
  systemd.services.stirling-pdf = {
    path = with pkgs; [
      (tesseract.override {
        enableLanguages = [
          "eng"
          "deu"
        ];
      })
      ghostscript
      libreoffice
      ocrmypdf
      poppler-utils
      qpdf
      unpaper
    ];
    serviceConfig = {
      SupplementaryGroups = [ "media" ];
      ReadWritePaths = [ "/srv/data/documents/pdf" ];
    };
  };

  services.tinyauth = {
    enable = true;
    environmentFile = config.age.secrets.tinyauth-oidc.path;
    settings = {
      ANALYTICS_ENABLED = false;
      APPURL = "https://sso.lstr-261.eu";
      AUTH_TRUSTEDPROXIES = "127.0.0.1/32,::1/128";
      OAUTH_AUTOREDIRECT = "pocketid";
      OAUTH_PROVIDERS_POCKETID_AUTHURL = "https://auth.lstr-261.eu/authorize";
      OAUTH_PROVIDERS_POCKETID_NAME = "Pocket ID";
      OAUTH_PROVIDERS_POCKETID_REDIRECTURL = "https://sso.lstr-261.eu/api/oauth/callback/pocketid";
      OAUTH_PROVIDERS_POCKETID_SCOPES = "openid email profile groups";
      OAUTH_PROVIDERS_POCKETID_TOKENURL = "https://auth.lstr-261.eu/api/oidc/token";
      OAUTH_PROVIDERS_POCKETID_USERINFOURL = "https://auth.lstr-261.eu/api/oidc/userinfo";
      SERVER_ADDRESS = "127.0.0.1";
      SERVER_PORT = 1412;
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
