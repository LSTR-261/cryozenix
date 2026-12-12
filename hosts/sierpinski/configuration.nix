{ pkgs, ... }:
{
  imports = [
    ./disko.nix
    ./hardware.nix
    ./services.nix
  ];

  # ── Headless Server Overrides ──────────────────────────────
  services.netbird.enable = false;
  services.kmscon.enable = false; # Avoids BMC AST2500/Matrox 2D VGA hwaccel issues
  services.udisks2.enable = false;

  # ── Networking, SSH & Wake-on-LAN ──────────────────────────
  services.openssh.settings.PasswordAuthentication = false;
  programs.mosh.enable = true;

  users.users.lstr-261.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJ2nWSUGbnZ59Y4BbA6DT08Q9vvoFz8n/zmEfzbvKGoM unil@lenminipc"
  ];

  # Automatically enable Wake-on-LAN on all physical wired NICs regardless of PCIe slot naming
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="net", KERNEL=="en*|eth*", RUN+="${pkgs.ethtool}/bin/ethtool -s $name wol g"
  '';

  # Assumes 10.200.4.198 via router DHCP reservation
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
