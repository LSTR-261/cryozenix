```text
╔══════════════════════════════════════════════════════════════════════╗
║  AEON // TECHNISCHES HANDBUCH                        DOK-NR. NIX-261 ║
║  SYSTEMKONFIGURATION & BETRIEBSORDNUNG          FREIGABE: REPLIKA-T  ║
╚══════════════════════════════════════════════════════════════════════╝
```

### `< 01 / 05 >` ÜBERSICHT — REGISTERED FACILITIES

Declarative NixOS + Home Manager fleet specification assigned to **Replika Unit `LSTR-261`**. Storage topologies are provisioned via **Disko**, classified credentials via **Agenix**, visual calibration via **Cryostylix**, and command telemetry via **Glance** (`LENG // LEITSTELLE`).

| Designation | Classification | Calibration | Assigned Function |
| :--- | :--- | :--- | :--- |
| **`penrose`** | Field Workstation | `vesper` | Niri / Noctalia desktop, Artcraft suite, PipeWire, Steam |
| **`leng`** | Relay & Archive | `rose-pine` | Primary server, Caddy (`*.lstr-261.eu`), Glance (`AEON // LSTR-261`), Forgejo, Immich, Jellyfin, Vaultwarden, KVM/Podman |
| **`sierpinski`** | Burst Compute (`S-23`) | `black-metal-bathory` | Headless CUDA unit (Xeon Gold 5318N 48T, Tesla T4, Ollama, Open WebUI, Blender) & `ssh-ng` Nix builder |

---

### `< 02 / 05 >` ARCHITEKTUR — DIRECTORY MANIFEST

```text
.
├── flake.nix        # Input lock & host synthesis entry point
├── install.sh       # AEON // Systemprovisionierung TUI (DOK-NR. INST-261)
├── templates/       # New-host wizard & Disko layouts (ext4, btrfs, LUKS2, swap)
├── lib/             # Host loader (loadHosts) and out-of-store symlink helpers
├── hosts/           # Hardware, Disko partitions, Glance deck & facility services
├── modules/         # Shared NixOS (base, desktop, netbird, btrfs) & Home Manager base
└── users/lstr-261/  # Operator environment (Fish, Helix, Yazi, S-23 control scripts)
```

---

### `< 03 / 05 >` PROVISIONIERUNG — BARE-METAL DEPLOYMENT

Provision an existing facility or synthesize a new Replika node via `install.sh` (`DOK-NR. INST-261`). The installer bootstraps its own dependencies (`gum`, `jq`, `curl`, `git`), validates `nix eval` before touching any storage media, filters out live installer disks, supports LUKS2 encryption / swapfiles / BIOS fallback, and archives the session log to `/var/log/nixos-install.log`.

```sh
./install.sh                  # Interactive TUI (existing host or new-host wizard)
./install.sh --dry-run        # Full scratch-copy simulation & flake evaluation (non-destructive)
./install.sh --host penrose --disk /dev/nvme0n1 --prebuild --yes --no-passwords --reboot
```

Or apply directly on an already provisioned node:

```sh
sudo nixos-rebuild switch --flake .#<designation>
```

---

### `< 04 / 05 >` BETRIEBSABLÄUFE — OPERATIONAL PROCEDURES

Standard operator abbreviations (Fish shell):

```sh
rb            # nh os switch                    — Rebuild active node
rbs           # nh os switch (--build-host)     — Offload build to sierpinski
nfu / nfc     # nix flake update / check        — Update and verify inputs
s             # agenix -e                       — Edit classified secrets
```

**Facility `S-23 SIERPINSKI` Telemetry & Control** (also available via `glance.lstr-261.eu`):

```sh
spw / sps     # sierpinski-wake / -status       — Dispatch WoL / query link & GPU state
splock        # sierpinski-hold                 — Toggle persistent hold-awake lock on S-23
sphib / spoff # systemctl hibernate / poweroff  — 0W NVMe hibernate (keeps RAM) or full poweroff
spsleep       # systemctl suspend               — Fast s2idle suspend on S-23
sprb          # nh os switch -H sierpinski      — Auto-wake & remote-deploy S-23 configuration
sphold <cmd>  # systemd-inhibit ... <cmd>       — Suppress idle hibernate for duration of <cmd>
```

---

### `< 05 / 05 >` HINWEIS — RESOURCE DIRECTIVE

> **▲ REPLIKA-USER — REMEMBER:** Do not waste power, for it is a resource of the Nation. Facility **`sierpinski`** automatically hibernates to NVMe (0W) after **30 minutes** of continuous inactivity (`sierpinski-autoshutdown.timer`). `rbs` and `sprb` dispatch WoL automatically when S-23 is hibernated; use `splock` (or Glance's `◈ HOLD AWAKE` button) or wrap unattended jobs with `sphold`.
>
> *Status legend across AEON interfaces: `●` nominal / online · `▲` caution · `◈` standby / locked · `■` fault / halt*
