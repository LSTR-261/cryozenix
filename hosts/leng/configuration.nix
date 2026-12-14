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
    ../../modules/nixos/netbird.nix
    inputs.agenix.nixosModules.default
    inputs.copyparty.nixosModules.default
  ];

  # ── Storage ────────────────────────────────────────────────
  fileSystems."/srv/data" = {
    device = "/dev/disk/by-id/nvme-WUS4BB096D7P3E3_A08E4F0F_1-part1";
    fsType = "ext4";
    options = [
      "nofail"
      "defaults"
    ];
  };

  boot.supportedFilesystems = [
    "exfat"
    "ntfs"
  ];

  # ── Networking & SSH ───────────────────────────────────────
  services.netbird.useRoutingFeatures = "both";
  services.openssh.settings.PasswordAuthentication = false;
  programs.mosh.enable = true;
  networking.interfaces.enp42s0.wakeOnLan.enable = true;

  # Allow services to bind 10.200.4.124 before DHCP finishes at boot
  boot.kernel.sysctl."net.ipv4.ip_nonlocal_bind" = 1;

  # Ignore Fritz!Box DHCP DNS (10.200.4.7) and use local AdGuard Home
  networking.networkmanager.dns = lib.mkForce "none";
  networking.nameservers = [ "127.0.0.1" ];

  networking.firewall = {
    enable = true;
    trustedInterfaces = [ "wt0" ];
    # Clamp TCP MSS for cellular/464XLAT + NetBird relay overhead when routing 10.200.4.0/24 over wt0
    extraCommands = ''
      iptables -t mangle -C FORWARD -o wt0 -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1200 2>/dev/null || \
        iptables -t mangle -A FORWARD -o wt0 -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1200
      iptables -t mangle -C OUTPUT -o wt0 -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1200 2>/dev/null || \
        iptables -t mangle -A OUTPUT -o wt0 -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1200
    '';
    allowedTCPPorts = [
      22
      53 # AdGuard Home DNS
      80
      443
      25565 # Minecraft Java
    ];
    allowedUDPPorts = [
      9 # Wake-on-LAN
      53 # AdGuard Home DNS
      443 # Caddy HTTP/3 (QUIC)
      24454 # Minecraft Simple Voice Chat
    ];
  };

  # ── Virtualisation ─────────────────────────────────────────
  virtualisation = {
    podman = {
      enable = true;
      dockerCompat = true;
      defaultNetwork.settings.dns_enabled = true;
    };

    libvirtd = {
      enable = true;
      qemu = {
        package = pkgs.qemu_kvm;
        runAsRoot = true;
        swtpm.enable = true; # Required by Windows 11
      };
    };
  };

  systemd.tmpfiles.rules = [
    "d /srv/data/vms 0750 root libvirtd -"
  ];

  users.users.lstr-261 = {
    autoSubUidGidRange = true;
    linger = true;
  };

  # ── Fonts & Packages ───────────────────────────────────────
  fonts.packages = with pkgs; [
    caladea
    carlito
    fira-code
    fira-math
    fira-sans
    ibm-plex
    inter
    lato
    liberation_ttf
    libertinus
    lora
    montserrat
    newcomputermodern
    noto-fonts
    noto-fonts-color-emoji
    source-sans
    source-serif
  ];

  environment.systemPackages = with pkgs; [
    btop-rocm
    pandoc
    podman-compose
    virt-manager
  ];
}
