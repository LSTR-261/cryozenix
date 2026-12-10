{
  pkgs,
  inputs,
  config,
  ...
}:
{
  imports = [
    ./disko.nix
    ./hardware.nix
    ./services.nix
    ../../modules/nixos/sierpinski-builder.nix
    inputs.agenix.nixosModules.default
    inputs.copyparty.nixosModules.default
  ];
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
  services.udisks2.enable = true;

  # stylix.enable = true;
  # stylix = {
  #   autoEnable = false;
  #   base16Scheme = "${pkgs.base16-schemes}/share/themes/uwunicorn.yaml"; # black-metal-bathory
  #   polarity = "dark";
  #   targets = {
  #     console.enable = true;
  #     glance.enable = true;
  #     kmscon.enable = true;
  #     limine.enable = true;
  #     plymouth.enable = true;
  #   };
  # };

  programs.nh.enable = true;
  services.openssh.enable = true;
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

  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    defaultNetwork.settings.dns_enabled = true;
  };
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      runAsRoot = true;
      swtpm.enable = true; # Required by Windows 11
    };
  };
  systemd.tmpfiles.rules = [
    "d /srv/data/vms 0750 root libvirtd -"
  ];
  users.users.lstr-261.autoSubUidGidRange = true;
  users.users.lstr-261.linger = true;

  fonts.packages = with pkgs; [
    inter
    lato
    montserrat
    fira-sans
    fira-math
    fira-code
    ibm-plex
    lora
    source-sans
    source-serif
    liberation_ttf
    carlito
    caladea
    noto-fonts
    noto-fonts-color-emoji
    libertinus
    newcomputermodern
  ];
  environment.systemPackages = with pkgs; [
    btop-rocm
    podman-compose
    virt-manager
    tldr
    bat
    pandoc

    inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  system.stateVersion = "26.05";
}
