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
  boot.blacklistedKernelModules = [ "amdgpu" ];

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
  hardware.opentabletdriver.enable = true;
  environment.systemPackages = with pkgs; [
    opentabletdriver
    lact
    ddcutil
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
