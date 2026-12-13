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

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "nvme"
    "usb_storage"
    "sd_mod"
    "rtsx_pci_sdmmc"
  ];
  boot.initrd.kernelModules = [
    "vfio_pci"
    "vfio"
    "vfio_iommu_type1"
  ];
  boot.kernelModules = [
    "amdgpu"
    "kvm-amd"
  ];
  boot.blacklistedKernelModules = [
    "nouveau"
    "nvidia"
    "nvidiafb"
  ];
  boot.extraModulePackages = [ ];
  boot.kernelParams = [
    "amd_iommu=force_enable"
    "iommu=pt"
    "vfio-pci.ids=10de:1fb0,10de:10fa"
    # "video=efifb:off"
    # "initcall_blacklist=sysfb_init"
  ];
  boot.extraModprobeConfig = ''
    options vfio-pci disable_idle_d3=0
  '';
  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
