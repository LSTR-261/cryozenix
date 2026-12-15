{
  disko.devices = {
    disk.main = {
      type = "disk";
      device = "{{DISK_DEVICE}}";
      content = {
        type = "gpt";
        partitions = {
          # BIOS boot partition (used by Limine on legacy BIOS; harmless on UEFI)
          boot = {
            size = "1M";
            type = "EF02";
            priority = 1;
          };
          ESP = {
            size = "1G";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [ "umask=0077" ];
            };
          };
          luks = {
            size = "100%";
            content = {
              type = "luks";
              name = "cryptroot";
              # Only read once by disko while formatting; the passphrase is
              # prompted for in the initrd at every boot.
              passwordFile = "{{LUKS_KEY_FILE}}";
              settings.allowDiscards = true;
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/";
                mountOptions = [ "noatime" ];
              };
            };
          };
        };
      };
    };
  };
}
