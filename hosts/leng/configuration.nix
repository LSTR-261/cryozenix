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
    ./services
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
  stylix.enable = true;
  stylix = {
    base16Scheme = "${pkgs.base16-schemes}/share/themes/black-metal-bathory.yaml";
    polarity = "dark";
    fonts = {
      monospace.name = "Maple Mono NF";
      monospace.package = pkgs.maple-mono.NF;
    };
  };
  programs.nh.enable = true;
  services.openssh.enable = true;
  services.openssh.settings.PasswordAuthentication = false;
  programs.mosh.enable = true;
  networking.interfaces.enp4s0.wakeOnLan.enable = true;
  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
    "net.ipv6.conf.all.forwarding" = 1;
  };
  networking.firewall = {
    enable = true;
    trustedInterfaces = [ "wt0" ];
    allowedTCPPorts = [ 22 ];
    allowedUDPPorts = [
      9
      51820
    ];
  };

  programs.nix-ld.enable = true;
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
      ovmf = {
        enable = true;
        packages = [
          (pkgs.OVMF.override {
            secureBoot = true;
            tpmSupport = true;
          }).fd
        ];
      };
    };
  };
  systemd.tmpfiles.rules = [
    "d /srv/data/vms 0750 libvirtd libvirtd - +C"
  ];
  users.users.lstr-261.autoSubUidGidRange = true;
  users.users.lstr-261.linger = true;

  environment.systemPackages = with pkgs; [
    btop-cuda
    podman-compose
    inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  system.stateVersion = "26.05";
}
