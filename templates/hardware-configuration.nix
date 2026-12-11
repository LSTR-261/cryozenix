# Placeholder — overwritten automatically by install.sh via
# `nixos-generate-config --no-filesystems --root /mnt --show-hardware-config`
{ lib, ... }:
{
  nixpkgs.hostPlatform = lib.mkDefault "{{SYSTEM}}";
}
