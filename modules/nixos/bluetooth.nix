{ pkgs, ... }:
{
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General.Experimental = true;
      General.FastConnectable = true;
      Policy.AutoEnable = true;
    };
  };
  services.pipewire.wireplumber.extraConfig = {
    "10-bluetooth-policy" = {
      "wireplumber.settings" = {
        "bluetooth.autoswitch-to-headset-profile" = false;
      };
    };
  };

  hardware.firmware = [ pkgs.linux-firmware ];
  hardware.enableAllFirmware = true;
  hardware.enableRedistributableFirmware = true;
  boot.kernelParams = [
    "usbcore.autosuspend=-1"
    "pcie_aspm=off"
  ];

}
