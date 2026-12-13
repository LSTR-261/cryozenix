{
  config,
  lib,
  modulesPath,
  ...
}:
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  # Supermicro X12DPi-NT6: Intel Xeon Gold 5318N (24c/48t) + Micron 7450 1.92 TB NVMe
  boot.loader.timeout = 1;
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "nvme"
    "megaraid_sas"
    "mpt3sas"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.extraModulePackages = [ ];

  # Mount /tmp in DDR4 ECC RAM (~64 GiB of 128 GiB) for fast Nix builds & render scratch
  boot.tmp = {
    useTmpfs = true;
    tmpfsSize = "50%";
    cleanOnBoot = true;
  };

  # 128 GiB swapfile on Micron 7450 NVMe for reliable full-RAM ACPI S4 Hibernation
  # (systemd-sleep automatically records UUID + physical ext4 offset in EFI HibernateLocation)
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 131072;
    }
  ];

  services.fstrim.enable = true;
  services.irqbalance.enable = true;

  powerManagement = {
    enable = true;
    cpuFreqGovernor = "schedutil";
  };

  nix.settings = {
    max-jobs = "auto";
    cores = 0; # Allow derivations to scale across all 48 threads
  };

  # Headless NVIDIA Tesla T4 (16 GB GDDR6, Turing TU104GL) — CUDA + OptiX + NVENC
  # Preserve VRAM to /var/tmp on NVMe (never /tmp tmpfs) across S4 Hibernate & Suspend
  boot.extraModprobeConfig = ''
    options nvidia NVreg_TemporaryFilePath=/var/tmp
  '';
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
    nvidiaSettings = false;
    nvidiaPersistenced = true; # Keeps T4 initialized in low-power P8 idle state (~15W)
    powerManagement.enable = true;
  };
  hardware.nvidia-container-toolkit.enable = true;

  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.enableRedistributableFirmware = lib.mkDefault true;
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
