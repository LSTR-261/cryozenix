{
  pkgs,
  lib,
  inputs,
  ...
}:
{
  imports = [
    ./disko.nix
    ./hardware.nix
    ./services.nix
    inputs.agenix.nixosModules.default
  ];

  # ── Networking, SSH & Wake-on-LAN ──────────────────────────
  # Use leng's AdGuard Home (10.200.4.124) instead of Fritz!Box DHCP DNS (10.200.4.7)
  networking.networkmanager.dns = lib.mkForce "none";
  networking.nameservers = [ "10.200.4.124" ];
  services.openssh.settings.PasswordAuthentication = false;
  programs.mosh.enable = true;

  # Allow non-interactive remote hibernate/sleep/poweroff/kexec from leng (Glance S-23 deck) & penrose
  security.sudo.extraRules = [
    {
      users = [ "lstr-261" ];
      commands = [
        {
          command = "/run/current-system/sw/bin/systemctl hibernate";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/run/current-system/sw/bin/systemctl --no-block hibernate";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/run/current-system/sw/bin/systemctl poweroff";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/run/current-system/sw/bin/systemctl --no-block poweroff";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/run/current-system/sw/bin/systemctl suspend";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/run/current-system/sw/bin/systemctl --no-block suspend";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/run/current-system/sw/bin/systemctl kexec";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  # Allow wheel users (lstr-261) to hold shutdown/sleep inhibitors (`sphold`) over headless SSH
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if ((action.id == "org.freedesktop.login1.inhibit-block-shutdown" ||
           action.id == "org.freedesktop.login1.inhibit-block-sleep" ||
           action.id == "org.freedesktop.login1.inhibit-delay-shutdown" ||
           action.id == "org.freedesktop.login1.inhibit-delay-sleep") &&
          subject.isInGroup("wheel")) {
        return polkit.Result.YES;
      }
    });
  '';

  users.users.lstr-261.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJ2nWSUGbnZ59Y4BbA6DT08Q9vvoFz8n/zmEfzbvKGoM unil@lenminipc"
  ];

  # Automatically enable Wake-on-LAN on all physical wired NICs regardless of PCIe slot naming
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="net", KERNEL=="en*|eth*", RUN+="${pkgs.ethtool}/bin/ethtool -s $name wol g"
  '';

  # Assumes sierpinski via router DHCP reservation
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      22 # SSH & remote Nix builder
      8080 # Open WebUI (proxied via leng Caddy at ai.lstr-261.eu)
      11434 # Ollama CUDA API (proxied via leng Caddy at ollama.lstr-261.eu & direct LAN)
    ];
    allowedUDPPorts = [
      9 # Wake-on-LAN
    ];
  };

  # ── Storage & Containers ───────────────────────────────────
  systemd.tmpfiles.rules = [
    "d /run/sierpinski-autoshutdown 0775 root wheel -"
    "d /srv/data 0755 lstr-261 users -"
    "d /srv/data/models 0755 lstr-261 users -"
    "d /srv/data/renders 0755 lstr-261 users -"
    "d /srv/data/shared 0755 lstr-261 users -"
    "d /srv/data/workspace 0755 lstr-261 users -"
  ];

  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    defaultNetwork.settings.dns_enabled = true;
  };
  users.users.lstr-261.autoSubUidGidRange = true;

  # ── Packages ───────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    # (blender.override { cudaSupport = true; })
    blender
    btop-cuda
    ethtool
    ffmpeg-full
    lm_sensors
    numactl
    podman-compose
    rsync
    tmux
  ];
}
