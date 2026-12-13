{
  pkgs,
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
  services.openssh = {
    ports = [ 2222 ];
    settings.PasswordAuthentication = false;
  };
  programs.mosh.enable = true;
  networking.interfaces.enp42s0.wakeOnLan.enable = true;

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      22 # Forgejo isolated Git-SSH
      80
      443
      2222 # System OpenSSH (sshd)
      25565 # Minecraft Java
    ];
    allowedUDPPorts = [
      9 # Wake-on-LAN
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
