# UNIT // `penrose`

```text
DESIGNATION : PENROSE // PRIMARY WORKSTATION
ROLE        : SCOUT VESSEL — DESKTOP, DEVELOPMENT, CREATIVE & GAMING
SYSTEM      : x86_64-linux
OPERATOR    : lstr-261
THEME       : vesper (cryostylix)
```

Daily-driver workstation running a Wayland/Niri desktop, Cryostylix `vesper` theming, creative/engineering tools, and gaming/emulation workloads. Inherits the shared fleet baseline from [`modules/`](../../modules/README.md) and offloads heavy Nix builds to `sierpinski` when online.

---

## Files

| File | Purpose |
| :--- | :--- |
| [`configuration.nix`](configuration.nix) | Desktop stack, Cryostylix fonts/icons/cursors, system services & packages |
| [`home.nix`](home.nix) | User-level GUI apps, browsers, Zed editor, terminal & emulation stack |
| [`hardware.nix`](hardware.nix) | AMD CPU, NVIDIA `legacy_580`, zram, Bluetooth, tablet & controller rules |
| [`disko.nix`](disko.nix) | Declarative GPT + Btrfs subvolume layout on NVMe |

---

## Hardware Specification

| Component | Spec | Notes |
| :--- | :--- | :--- |
| **CPU** | AMD Ryzen 7 7700 (8C / 16T) | `kvm-amd`, `amd_pstate=active`, `powersave` governor, `cores = 0` |
| **Motherboard** | B650 | `fwupd` enabled |
| **GPU** | NVIDIA GeForce GTX 1070 | Proprietary `legacy_580` driver, modesetting, VA-API (`NVD_BACKEND=direct`), `amdgpu` blacklisted, `lact` enabled |
| **Memory** | 32 GB DDR5-6000 | `zstd` zram swap (25% of RAM) |
| **Storage** | 1 TB `WD_BLACK SN770` NVMe | Declarative GPT + Btrfs via [`disko.nix`](disko.nix) |

### Storage & Peripherals

- **Partitioning (`disko.nix`)**: 512 MiB `ESP` (`vfat`, `/boot`) + Btrfs root (`compress=zstd`, `noatime`) with subvolumes `/root` (`/`), `/home`, `/nix`, and `/home/.snapshots`.
- **Maintenance**: Paired with [`modules/nixos/btrfs.nix`](../../modules/nixos/btrfs.nix) for monthly scrub, `fstrim`, and Snapper `/home` timeline snapshots (`5` hourly, `7` daily).
- **Peripherals**: Bluetooth (`powerOnBoot`, `FastConnectable`), Logitech wireless, OpenTabletDriver, DDC/CI (`ddcutil`, `i2c-dev`), Steam hardware rules, and custom udev rules for 8BitDo controllers (`2dc8:310b` XInput / `2dc8:6012` DInput + gyro/paddles).

---

## Desktop Environment

- **Compositor & Shell**: Niri + Noctalia (`noctalia-greeter` with `eu` keyboard layout) and `xwayland` / `xwayland-satellite`.
- **Theming (`cryostylix` — `vesper`)**:
  - Fonts: `Inter` (sans), `Libertinus Serif` (serif), `Maple Mono NF` (mono), `Noto Color Emoji`
  - Cursor: `Capitaine Cursors (Gruvbox)` (24px)
  - Icons: `MoreWaita`
- **Core Services**: PipeWire (ALSA 32-bit, PulseAudio) + RTKit, Avahi mDNS, Flatpak, GVfs, Tumbler, LocalSend, Bazarr, `virt-manager`.

---

## Installed Stacks

| Category | Packages & Programs |
| :--- | :--- |
| **Browsers** | Zen Browser (hardened policies), Brave Origin, Qutebrowser |
| **Development** | Zed Editor (Helix mode; Nix, Typst, VHDL via `verilator`/`svls`/`ghdl`), PlatformIO, `clang-tools`, `.NET` SDK/runtime, Obsidian |
| **Terminal & Files** | Alacritty (`0.8` opacity), Superfile, Nautilus (+ Sushi, File Roller) |
| **Creative & Media** | Artcraft suite (`photocraft`, `vectorcraft`, `filmcraft`, `lightcraft`, `pdfcraft`, `soundcraft`, `wordcraft`, `gridcraft`, `deckcraft`, `cadcraft`), Krita, MuseScore, Jellyfin MPV Shim, Spotify Player, Cine, Loupe, Papers |
| **Gaming & Emulation** | Steam, GameMode, Moonlight-Qt, Heroic, PrismLauncher, Wine + Winetricks + `umu-launcher`, `osu-lazer-bin`, Cemu, Eden, Ryubing |
| **Communications** | Signal Desktop, Vesktop (system Vencord) |

---

## Opt-In Modules & Fleet Integration

- **`modules/nixos/btrfs.nix`**: Btrfs maintenance and Snapper snapshots on `/home`.
- **`modules/nixos/sierpinski-builder.nix`**: Distributed Nix builds routed to `sierpinski` (`10.200.4.198`) with automatic local fallback.
- **`inputs.artcraft`** & **`inputs.zen-browser`**: Workstation-only flake modules.

---

## Operations

```sh
# Rebuild locally
nh os switch

# Rebuild with build offloading to sierpinski
nh os switch --build-host lstr-261@sierpinski
```
