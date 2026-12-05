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
    "k10temp"
    "i2c-dev"
    "ddcci_backlight"
  ];
  boot.kernelParams = [
    "amd_pstate=active"
  ];
  boot.blacklistedKernelModules = [ "amdgpu" ];

  powerManagement = {
    enable = true;
    cpuFreqGovernor = "powersave";
  };
  nix.settings = {
    max-jobs = "auto";
    cores = 0; # Uses all 16 threads when building derivations locally
  };

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 25; # Uses up to 25% of your DDR5 RAM capacity as compressed swap
  };
  services.fwupd.enable = true;

  # boot.extraModulePackages = [ config.boot.kernelPackages.ddcci-driver ];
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
  hardware.logitech.wireless.enable = true;
  hardware.opentabletdriver.enable = true;
  environment.systemPackages = with pkgs; [
    opentabletdriver
    lact
    ddcutil
    lm_sensors
    vulkan-tools
  ];
  hardware.i2c.enable = true;
  services.lact.enable = true;
  hardware.uinput.enable = true;
  hardware.steam-hardware.enable = true;
  services.udev.packages = with pkgs; [
    game-devices-udev-rules
  ];
  services.udev.extraRules = ''
    # XInput mode (2dc8:310b) - Bind to xpad driver & grant read/write access
    ACTION=="add", ATTRS{idVendor}=="2dc8", ATTRS{idProduct}=="310b", MODE="0666", TAG+="uaccess", RUN+="${pkgs.kmod}/bin/modprobe xpad", RUN+="${pkgs.runtimeShell} -c 'echo 2dc8 310b > /sys/bus/usb/drivers/xpad/new_id'"

    # DInput mode (2dc8:6012) & HID raw access for Steam Input (Gyro + Extra Paddles)
    KERNEL=="hidraw*", ATTRS{idVendor}=="2dc8", ATTRS{idProduct}=="310b", MODE="0666", TAG+="uaccess"
    KERNEL=="hidraw*", ATTRS{idVendor}=="2dc8", ATTRS{idProduct}=="6012", MODE="0666", TAG+="uaccess"
    SUBSYSTEM=="input", ATTRS{idVendor}=="2dc8", ATTRS{idProduct}=="6012", MODE="0666", TAG+="uaccess"
  '';
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General.Experimental = true;
      General.FastConnectable = true;
      Policy.AutoEnable = true;
    };
  };

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
