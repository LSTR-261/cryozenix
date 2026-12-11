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
    # ../../modules/nixos/sierpinski-builder.nix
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
  services.openssh.settings.PasswordAuthentication = false;
  programs.mosh.enable = true;
  networking.interfaces.enp42s0.wakeOnLan.enable = true;

  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
    "net.ipv6.conf.all.forwarding" = 1;
  };

  networking.firewall = {
    enable = true;
    trustedInterfaces = [ "wt0" ];
    allowedTCPPorts = [
      22
      80
      443
    ];
    allowedUDPPorts = [
      9
      51820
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
    inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
