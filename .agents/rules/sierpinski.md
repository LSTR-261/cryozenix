# Sierpinski — Burst Compute Server

`sierpinski` is an on-demand, LAN-only NixOS compute/render/AI server designed to stay powered off when unused (~200 W idle, ~10 min motherboard POST) and wake on demand.

## Hardware & OS Layout
- **CPU / RAM:** 2× Intel Xeon Silver (56 cores / 112 threads), 256 GB DDR4 ECC
- **GPU:** NVIDIA Tesla T4 (16 GB GDDR6, Turing `TU104GL`) — headless CUDA/OptiX/NVENC (`open = true`, `nvidiaPersistenced = true`, `nvidiaPackages.production`)
- **Disk:** 22110 M.2 NVMe SSD formatted with `ext4` (`noatime`) + 1 GB EFI via [hosts/sierpinski/disko.nix](hosts/sierpinski/disko.nix)
- **RAM Scratch:** `/tmp` mounted as `tmpfs` (`50%` / ~128 GB) in [hosts/sierpinski/hardware.nix](hosts/sierpinski/hardware.nix)
- **Local Data:** `/srv/data/{workspace,shared,renders,models}` owned by `lstr-261:users`, symlinked into `~/` via [hosts/sierpinski/home.nix](hosts/sierpinski/home.nix) (independent from `leng`'s `/srv/data`)

## Networking & Netbird
- **Local IP:** `10.200.4.198` (subnet `10.200.4.0/24`, same LAN as `penrose` `10.200.4.41` and `leng`)
- **Netbird disabled** (`services.netbird.enable = false`): avoids WireGuard overhead on large Nix store transfers and stale tunnel handshakes on a mostly-off host.
- **External access:** Reverse-proxied through `leng`'s Caddy (`ai.lstr-261.eu` → `:8080`, `ollama.lstr-261.eu` → `:11434`) in [hosts/leng/services.nix](hosts/leng/services.nix); remote SSH via `ProxyJump` through `leng`.
- **Fail-fast SSH:** Non-`sierpinski` hosts get `10.200.4.198 sierpinski` + `ConnectTimeout 2` in [modules/nixos/default.nix](modules/nixos/default.nix) so Nix falls back locally within ~2s when `sierpinski` is off.

## Services & Remote Building
- **Remote Nix Builder:** `nix.sshServe` (`ssh-ng`, writable store) enabled in [hosts/sierpinski/services.nix](hosts/sierpinski/services.nix); imported on `penrose` and `leng` via [modules/nixos/sierpinski-builder.nix](modules/nixos/sierpinski-builder.nix) (`maxJobs = 56`, `speedFactor = 10`, `builders-use-substitutes = true`).
  - *Requirement on `leng`:* ensure `/home/lstr-261/.ssh/id_ed25519` exists on `leng` and its `.pub` key is in [users/lstr-261/default.nix](users/lstr-261/default.nix).
- **AI Stack:** `ollama-cuda` (`:11434`, `OLLAMA_KEEP_ALIVE = "15m"`) + `open-webui` (`:8080`).
- **Auto-Shutdown Failsafe:** `sierpinski-autoshutdown.timer` runs [hosts/sierpinski/scripts/autoshutdown.sh](hosts/sierpinski/scripts/autoshutdown.sh) every 5 min after a 20 min boot grace period and powers off after ~30 min (6 checks) of continuous idleness.
  - Stays awake if any of: `systemd-inhibit` shutdown lock, active login session, established `:22` SSH/builder connection, `nixbld*`/`blender`/`ffmpeg`/`llama-server` process, 1m load > `2.00`, or Tesla T4 utilization > 5% / active CUDA VRAM context.

## Fish Abbreviations & Scripts
Scripts live in `users/lstr-261/scripts/` (not inline in `.nix` files):
- `spw` ([sierpinski-wake.sh](users/lstr-261/scripts/sierpinski-wake.sh)) — Send WoL (auto-caches MAC from ARP, or pass `spw AA:BB:CC:DD:EE:FF` once), wait for SSH, and send desktop notification
- `sps` ([sierpinski-status.sh](users/lstr-261/scripts/sierpinski-status.sh)) — Show online/offline status, load, RAM, `/tmp` `tmpfs`, `/srv/data`, Tesla T4 stats, and auto-shutdown countdown
- `sp` / `spm` — `ssh sierpinski` / `mosh sierpinski`
- `sptop` / `spgpu` — Remote `btop` / `nvidia-smi`
- `spoff` / `spk` — Power off / `systemctl kexec` (~10s kernel reboot skipping the 10m POST)
- `sprb` / `rbs` — Deploy `sierpinski` remotely / build current host on `sierpinski`
- `sphold` — Prefix a command on `sierpinski` with `systemd-inhibit --what=shutdown`
- `sppush` / `sppull` — `rsync` `./` to `/srv/data/workspace/` or pull `/srv/data/renders/`

## Operational Notes
- **BIOS:** Enable Fast Boot / skip cold ECC memory re-training where safe, disable unused PXE/Option ROMs, and enable Wake-on-LAN.
- **0 W Standby (optional):** BMC still draws ~15–25 W when powered off; pairing a smart plug (via OpenHAB on `10.200.4.25`) with BIOS **Restore on AC Power Loss → Power On** gives 0 W standby.
