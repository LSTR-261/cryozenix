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

  # 2x Intel Xeon Silver (56 cores / 112 threads) + enterprise 22110 NVMe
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

  # Mount /tmp in DDR4 ECC RAM (~128 GB of 256 GB) for fast Nix builds & render scratch
  boot.tmp = {
    useTmpfs = true;
    tmpfsSize = "50%";
    cleanOnBoot = true;
  };

  services.fstrim.enable = true;
  services.irqbalance.enable = true;

  powerManagement = {
    enable = true;
    cpuFreqGovernor = "schedutil";
  };

  nix.settings = {
    max-jobs = "auto";
    cores = 0; # Allow derivations to scale across all 112 threads
  };

  # Headless NVIDIA Tesla T4 (16 GB GDDR6, Turing TU104GL) — CUDA + OptiX + NVENC
  hardware.graphics.enable32Bit = false;
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
    nvidiaSettings = false;
    nvidiaPersistenced = true; # Keeps T4 initialized in low-power P8 idle state (~10W)
    powerManagement.enable = false;
    # package = config.boot.kernelPackages.nvidiaPackages.production;
  };
  hardware.nvidia-container-toolkit.enable = true;

  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.enableRedistributableFirmware = lib.mkDefault true;
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
