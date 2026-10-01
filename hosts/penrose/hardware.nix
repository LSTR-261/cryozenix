{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "usb_storage"
    "sd_mod"
    "sdhci_pci"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [
    "kvm-amd"
    "i2c-dev"
    "ddcci_backlight"
  ];

  boot.extraModulePackages = [ config.boot.kernelPackages.ddcci-driver ];
  fileSystems."/home/lstr-261/Storage" = {
    device = "/dev/disk/by-uuid/26d4d94b-3521-498b-bffd-e03805beace9";
    fsType = "ext4";
    options = [
      "noauto"
    ];
  };
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    videoAcceleration = true;
    open = false;
    nvidiaSettings = false;
    package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
  };
  environment.sessionVariables = {
    # Wayland-specific rendering overrides
    NVD_BACKEND = "direct";
    LIBVA_DRIVER_NAME = "nvidia";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
    GBM_BACKEND = "nvidia-drm";

    # Prevent Electron / Chromium / SDL games from dropping to buggy native wayland pipes
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
  };
  environment.systemPackages = with pkgs; [
    lact
    ddcutil
  ];
  hardware.i2c.enable = true;
  services.lact.enable = true;
  hardware.uinput.enable = true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
