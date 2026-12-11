# COLONY // `leng`

```text
DESIGNATION : LENG // ALWAYS-ON PLANETARY SERVER
ROLE        : INFRASTRUCTURE HUB — REVERSE PROXY, SELF-HOSTED SERVICES, VMs & CONTAINERS
SYSTEM      : x86_64-linux
OPERATOR    : lstr-261
DOMAIN      : *.lstr-261.eu
THEME       : mona-lisa (cryostylix)
```

Always-on home server hosting personal infrastructure, media, documents, Git, and reverse-proxying services across `*.lstr-261.eu` (including LAN upstreams on `sierpinski`). Inherits the fleet baseline from [`modules/`](../../modules/README.md) and offloads heavy Nix builds to `sierpinski` when available.

---

## Files

| File | Purpose |
| :--- | :--- |
| [`configuration.nix`](configuration.nix) | Storage mounts, firewall, Podman, libvirtd/QEMU, fonts & system packages |
| [`services.nix`](services.nix) | Caddy wildcard reverse proxy, agenix secrets, tmpfiles & self-hosted services |
| [`advent.nix`](advent.nix) | Custom 7×7 Nonogram Advent Calendar systemd service (`:8099`) |
| [`home.nix`](home.nix) | Out-of-store symlinks from `~/` into `/srv/data/*` |
| [`hardware.nix`](hardware.nix) | AMD IOMMU & VFIO passthrough configuration for Quadro T1000 |
| [`disko.nix`](disko.nix) | Declarative GPT + `ext4` root layout on SATA |
| `secrets/` | Age-encrypted secrets (`porkbun-env.age`, `copyparty-pwd.age`) |

---

## Hardware Specification

| Component | Spec | Notes |
| :--- | :--- | :--- |
| **CPU** | AMD Ryzen 7 4700G (8C / 16T) | `kvm-amd`, `amd_iommu=force_enable`, `iommu=pt`, integrated Vega graphics (`btop-rocm`) |
| **Motherboard** | B550 | Wake-on-LAN enabled on `enp42s0` |
| **Memory** | 32 GB DDR4-2666 | — |
| **Passthrough GPU** | NVIDIA Quadro T1000 | PCI IDs `10de:1fb0,10de:10fa` isolated via `vfio-pci` (`nouveau`/`nvidia` blacklisted) for VM passthrough |
| **OS Drive** | SATA (`/dev/sda`) | Declarative GPT (`EF02` 1 MiB, `ESP` 1 GiB `/boot`, `ext4` `/`) via [`disko.nix`](disko.nix) |
| **Data Drive** | 960 GB WD Ultrastar U.2 NVMe | `nvme-WUS4BB096D7P3E3` (`ext4`, `nofail`) mounted at `/srv/data` |

---

## Networking & Ingress

- **Reverse Proxy**: Caddy with the `caddy-dns/porkbun` plugin issuing wildcard TLS certificates for `*.lstr-261.eu` via DNS-01 (`porkbun-env.age`).
- **Firewall**: `wt0` (NetBird) trusted; TCP `22`, `80`, `443` and UDP `9` (WoL), `51820` open; IPv4 & IPv6 forwarding enabled.
- **Remote Access**: OpenSSH (`PasswordAuthentication = false`) and Mosh.

---

## Service Index (`*.lstr-261.eu`)

### Local Services

| Subdomain | Service | Notes |
| :--- | :--- | :--- |
| `glance.lstr-261.eu` | Glance | Dashboard (`/srv/data/workspace/glance.yml`) |
| `immich.lstr-261.eu` | Immich | Photo & video library (`/srv/data/immich`) |
| `vault.lstr-261.eu` | Vaultwarden | Password manager |
| `git.lstr-261.eu` | Forgejo | Git forge with LFS (`/srv/data/forgejo-lfs`) |
| `docs.lstr-261.eu` | Papra | Document archive (`/srv/data/papra`) |
| `pdf.lstr-261.eu` | Stirling-PDF | PDF toolkit |
| `tasks.lstr-261.eu` | Vikunja | Task & project management |
| `bin.lstr-261.eu` | MicroBin | Pastebin |
| `files.lstr-261.eu` | Copyparty | File sharing (`/srv/data/shared`, `copyparty-pwd.age`) |
| `tv.lstr-261.eu` | Jellyfin | Video streaming |
| `music.lstr-261.eu` | Navidrome | Music streaming (`/srv/data/music`) |
| `audio.lstr-261.eu` | Audiobookshelf | Audiobooks & podcasts |
| `recipes.lstr-261.eu` | Mealie | Recipe manager |
| `jupyter.lstr-261.eu` | JupyterLab | Python 3 study kernel (`numpy`, `scipy`, `pandas`, `matplotlib`) |
| `advent.lstr-261.eu` | Advent Calendar | Custom 7×7 Nonogram web app ([`advent.nix`](advent.nix)) |

### Proxied LAN / Local Upstreams

| Subdomain | Upstream | Purpose |
| :--- | :--- | :--- |
| `ai.lstr-261.eu` | `10.200.4.198:8080` | Open WebUI on `sierpinski` |
| `ollama.lstr-261.eu` | `10.200.4.198:11434` | Ollama CUDA API on `sierpinski` |
| `openhab.lstr-261.eu` | `10.200.4.25:8443` | Smart home controller |
| `typst.lstr-261.eu` | `127.0.0.1:23635` | Tinymist live Typst preview |

---

## Virtualisation & Storage Layout

- **KVM / libvirtd**: QEMU/KVM with `swtpm` (Windows 11 support), Quadro T1000 VFIO passthrough, and VM images stored in `/srv/data/vms`.
- **Containers**: Podman with `dockerCompat`, DNS enabled, and rootless `autoSubUidGidRange` + `linger` for `lstr-261`.
- **Data Directories (`/srv/data`)**: Managed via `systemd.tmpfiles.rules` with a shared `media` group (`GID 990`) across `navidrome`, `audiobookshelf`, `copyparty`, `jellyfin`, and `lstr-261`. Key folders are symlinked into `~/` by [`home.nix`](home.nix).

---

## Secrets & Operations

Secrets are managed with `agenix` (use `agenix -e <file>` or Fish abbr `s`).

```sh
# Rebuild locally
nh os switch

# Rebuild with build offloading to sierpinski
nh os switch --build-host lstr-261@sierpinski
```
