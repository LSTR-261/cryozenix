# FACILITY // `sierpinski`

```text
DESIGNATION : S-23 SIERPINSKI // EPHEMERAL COMPUTE FACILITY
ROLE        : HEADLESS BURST COMPUTE — CUDA/AI, RENDERING & REMOTE NIX BUILDER
SYSTEM      : x86_64-linux
ADDRESS     : 10.200.4.198 (LAN-ONLY)
OPERATOR    : lstr-261
THEME       : black-metal-bathory (cryostylix, terminal-only)
```

Headless, on-demand heavy compute server on Leng's local network. Woken via Wake-on-LAN for distributed Nix builds, CUDA/LLM inference, and Blender/FFmpeg rendering, then automatically powered off when continuously idle to avoid ~200W baseline draw.

---

## Files

| File | Purpose |
| :--- | :--- |
| [`configuration.nix`](configuration.nix) | LAN firewall, WoL udev rule, default overrides, Podman & compute packages |
| [`services.nix`](services.nix) | `nix.sshServe`, Ollama (CUDA), Open WebUI, and idle auto-shutdown timer |
| [`scripts/autoshutdown.sh`](scripts/autoshutdown.sh) | Idle-detection logic (inhibitors, SSH, CPU/build load, Tesla T4 CUDA activity) |
| [`home.nix`](home.nix) | Disables GTK/Qt theming targets; symlinks `~/` directories to `/srv/data/*` |
| [`hardware.nix`](hardware.nix) | Dual Xeon tuning, `tmpfs` `/tmp`, Tesla T4 open driver & container toolkit |
| [`disko.nix`](disko.nix) | Declarative GPT + `ext4` root layout on enterprise NVMe (`deviceDisk` arg) |

---

## Hardware Specification

| Component | Spec | Notes |
| :--- | :--- | :--- |
| **CPU** | 2× Intel Xeon Silver (56C / 112T) | `kvm-intel`, `schedutil` governor, `irqbalance`, `cores = 0` |
| **Memory** | 256 GB DDR4 ECC | `/tmp` mounted as `tmpfs` (50%, ~128 GB) for Nix builds & render scratch |
| **GPU** | NVIDIA Tesla T4 (16 GB GDDR6, TU104GL) | Open kernel module (`production`), `nvidiaPersistenced` (P8 idle ~10W), `nvidia-container-toolkit`, CUDA + OptiX + NVENC |
| **Storage** | Enterprise 22110 NVMe | Declarative GPT (`EF02` 1 MiB, `ESP` 1 GiB `/boot`, `ext4` `/` `noatime`) via [`disko.nix`](disko.nix); `fstrim` enabled |
| **BMC / Video** | AST2500 / Matrox 2D VGA | `kmscon` disabled to avoid 2D hwaccel issues |
| **Networking** | Wired LAN (`10.200.4.198`) | Automatic WoL (`ethtool -s <nic> wol g`) via udev on all `en*`/`eth*` NICs |

---

## Overrides to Fleet Defaults

Because `sierpinski` is an ephemeral headless LAN node, it overrides several defaults from [`modules/`](../../modules/README.md):

- `services.netbird.enable = false` (LAN-only, reached via `10.200.4.198` or `leng` reverse proxy)
- `services.kmscon.enable = false` (BMC VGA compatibility)
- `services.udisks2.enable = false`
- `hardware.graphics.enable32Bit = false`
- `cryostylix.targets.{gtk,qt}.enable = false`, `gtk.enable = false`, `qt.enable = false` in [`home.nix`](home.nix)

---

## Services & Networking

### Firewall

| Protocol | Port | Purpose |
| :--- | :--- | :--- |
| TCP | `22` | OpenSSH (`PasswordAuthentication = false`), Mosh, and `nix-ssh` remote builder |
| TCP | `8080` | Open WebUI (proxied by `leng` at `https://ai.lstr-261.eu`) |
| TCP | `11434` | Ollama CUDA API (proxied by `leng` at `https://ollama.lstr-261.eu` & direct LAN) |
| UDP | `9` | Wake-on-LAN |

### Active Services

- **Remote Nix Builder (`nix.sshServe`)**: Accepts `ssh-ng` builds from `penrose` and `leng` (via [`modules/nixos/sierpinski-builder.nix`](../../modules/nixos/sierpinski-builder.nix)), with `root`, `lstr-261`, and `nix-ssh` as `trusted-users`.
- **Ollama (`ollama-cuda`)**: Bound to `0.0.0.0:11434` with `OLLAMA_FLASH_ATTENTION = "1"` and `OLLAMA_KEEP_ALIVE = "15m"` so idle models unload and allow the Tesla T4 to return to P8 idle.
- **Open WebUI**: Bound to `0.0.0.0:8080`, backed by local Ollama (`127.0.0.1:11434`).
- **Compute Tooling & Workspace**: CUDA-enabled `blender`, `ffmpeg-full`, `btop-cuda`, Podman (`dockerCompat`, `podman-compose`), `numactl`, `rsync`, `tmux`. Data directories under `/srv/data` (`workspace`, `shared`, `renders`, `models`) are owned by `lstr-261:users` and symlinked into `~/`.

---

## Idle Auto-Shutdown Failsafe

Managed by `sierpinski-autoshutdown.timer` + [`scripts/autoshutdown.sh`](scripts/autoshutdown.sh):

- Waits through a **20-minute boot grace period**, then checks every **5 minutes**.
- Powers off after **6 consecutive idle checks (~30 minutes)**.
- Resets the idle counter whenever any of the following is active:
  - A `systemd-inhibit` shutdown lock (e.g. `sphold <command>`)
  - An active `loginctl` session or established SSH / `nix-ssh` connection on port `22`
  - Active `nixbld*`, `blender`, `ffmpeg`, or `llama-server` processes, or 1-minute load average `> 2.00`
  - Tesla T4 utilization `> 5%` or any active CUDA compute context (including loaded Ollama models)

---

## Operations

From `penrose` or `leng` (Fish abbreviations defined in [`users/lstr-261/home.nix`](../../users/lstr-261/home.nix)):

```sh
# Wake & inspect status
sierpinski-wake          # abbr: spw
sierpinski-status        # abbr: sps

# Connect & monitor
ssh sierpinski           # abbr: sp (mosh: spm)
ssh -t sierpinski btop   # abbr: sptop
ssh sierpinski nvidia-smi # abbr: spgpu

# Sync workspace / renders
rsync -avhP ./ sierpinski:/srv/data/workspace/  # abbr: sppush
rsync -avhP sierpinski:/srv/data/renders/ ./    # abbr: sppull

# Deploy configuration remotely
nh os switch -H sierpinski --target-host lstr-261@sierpinski --build-host lstr-261@sierpinski  # abbr: sprb

# Hold awake during manual jobs / power off / kexec reboot
systemd-inhibit --what=shutdown --why='Manual job' <cmd>  # abbr: sphold
ssh -t sierpinski sudo systemctl poweroff                 # abbr: spoff
ssh -t sierpinski sudo systemctl kexec                    # abbr: spk
```
