# AEON BASELINE // `modules`

```text
DESIGNATION : SHARED SYSTEM & OPERATOR DEFAULTS
SCOPE       : ALL HOSTS (AUTO-IMPORTED VIA lib/default.nix)
PRIORITY    : lib.mkDefault (OVERRIDABLE PER HOST)
```

Shared baseline configurations and opt-in NixOS/Home Manager modules applied across the fleet. Everything here defines the standard operating environment that individual hosts inherit and selectively override.

---

## Layout

```text
modules/
├── nixos/
│   ├── default.nix             # Auto-imported system baseline for every host
│   ├── btrfs.nix               # Opt-in Btrfs scrub, fstrim & Snapper timeline snapshots
│   └── sierpinski-builder.nix  # Opt-in remote Nix build offloading to S-23 Sierpinski
└── homeManager/
    └── default.nix             # Auto-imported Home Manager baseline (Cryostylix, GTK/Qt)
```

---

## Auto-Imported System Defaults (`modules/nixos/default.nix`)

Loaded automatically for every host by [`lib/default.nix`](../lib/default.nix). Scalar options are wrapped in `lib.mkDefault` so hosts can disable or override them directly (for example, `sierpinski` disables `netbird`, `kmscon`, and `udisks2`). List options are kept outside `mkDefault` so per-host lists merge cleanly instead of replacing the baseline.

| Subsystem | Baseline Configuration |
| :--- | :--- |
| **Nix & Store** | Unfree packages allowed; `nix-command` + `flakes` enabled; `auto-optimise-store`; weekly GC (`--delete-older-than 14d`); `cache.nixos-cuda.org` substituter |
| **Boot & Console** | `linuxPackages_latest`; Limine bootloader; `bootvine` enabled; `kmscon` with hardware acceleration |
| **Networking** | Hostname from `flake.nix`; NetworkManager; NetBird mesh VPN; OpenSSH |
| **Locale & Time** | `Europe/Berlin`, `en_US.UTF-8` |
| **Tooling & Runtime** | `nh` (pointed at `.config/nixos-config`); `nix-ld`; `udisks2`; base packages (`git`, `curl`, `dnsutils`, `pciutils`) |
| **Security & Graphics** | Polkit; `sudo.execWheelOnly`; 64-bit & 32-bit graphics support |
| **Sierpinski LAN Link** | On all hosts except `sierpinski`: static `/etc/hosts` entry for `10.200.4.198` (`sierpinski`) and fail-fast SSH config (`ConnectTimeout 2`, `ConnectionAttempts 1`) |

---

## Auto-Imported Home Manager Defaults (`modules/homeManager/default.nix`)

Loaded automatically for every user on every host (wrapped in `lib.mkDefault`):

- Enables **Cryostylix** along with `gtk` and `qt` theming targets (`cryostylix.targets.gtk`, `cryostylix.targets.qt`, `gtk.enable`, `qt.enable`).
- Headless hosts (such as `sierpinski`) override these targets to `false` in their host-level `home.nix`.

---

## Opt-In NixOS Modules

Imported explicitly in a host's `configuration.nix` when needed:

### `modules/nixos/btrfs.nix`
Used by hosts on Btrfs root/home layouts (e.g. `penrose`):
- Monthly `btrfs.autoScrub` on `/` and `/home`
- Periodic `fstrim`
- `snapper` timeline snapshots on `/home` (`5` hourly, `7` daily) accessible to the host's declared `users`

### `modules/nixos/sierpinski-builder.nix`
Used by hosts that offload Nix builds to `sierpinski` (e.g. `penrose`, `leng`):
- Enables `nix.distributedBuilds` with `builders-use-substitutes` and local `fallback = true`
- Registers `10.200.4.198` (`nix-ssh`, `ssh-ng`, `maxJobs = 56`, `speedFactor = 10`, `x86_64-linux` / `i686-linux`)

---

## Operator Baseline (`users/lstr-261/`)

Alongside the host defaults above, `loadHosts` imports the operator configuration from [`users/lstr-261/`](../users/lstr-261/home.nix) for every host listing `lstr-261`:

- **System account** (`users/lstr-261/default.nix`): Fish shell, authorized SSH keys, and standard operator groups (`wheel`, `networkmanager`, `podman`, `libvirtd`, `kvm`, `media`, hardware groups).
- **Shell & CLI** (`users/lstr-261/home.nix`): Fish (with fleet & Sierpinski abbreviations), Starship, Atuin, Zoxide, Yazi, Lazygit, `direnv` + `nix-direnv`, Git, Lean 4, `sierpinski-wake`, and `sierpinski-status`.
- **Editor**: Custom Helix (`gj1118-helix`) as default editor with Nix (`nixd`, `nixfmt`, `statix`, `deadnix`), Typst (`tinymist`, `typstyle`), and Lean LSP support.

---

## Adding a New Host (Template Notes)

When provisioning a new unit via `loadHosts` in [`flake.nix`](../flake.nix), only host-specific deltas are required:

1. Declare the host entry in `flake.nix` (`users`, `system`, optional `theme`).
2. Provide `hosts/<host>/configuration.nix` (hardware, Disko layout, host-specific services, and any overrides to `modules/nixos/default.nix`).
3. Provide `hosts/<host>/home.nix` (host-specific packages, desktop/headless overrides, and `home.stateVersion`).
