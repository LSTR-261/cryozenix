# EUSAN-NIX // `nixos-config`

```text
DESIGNATION : LSTR-261 // SYSTEM CONFIGURATION FLAKE
CHANNEL     : nixos-unstable
LOADER      : lib/default.nix (loadHosts)
OPERATOR    : lstr-261
```

Declarative NixOS & Home Manager flake managing the workstation, home server, and burst compute infrastructure for `lstr-261`.

---

## Fleet Manifest

| Designation | Role | Architecture | Theme (`cryostylix`) | Documentation |
| :--- | :--- | :--- | :--- | :--- |
| **`penrose`** | Primary workstation / scout vessel (Niri, Noctalia, creative & gaming) | `x86_64-linux` | `vesper` | [`hosts/penrose/README.md`](hosts/penrose/README.md) |
| **`leng`** | Always-on planetary server (Caddy `*.lstr-261.eu`, media, self-hosted services) | `x86_64-linux` | `mona-lisa` | [`hosts/leng/README.md`](hosts/leng/README.md) |
| **`sierpinski`** | S-23 heavy compute facility (ephemeral LAN GPU node, Ollama, remote Nix builder) | `x86_64-linux` | `black-metal-bathory` | [`hosts/sierpinski/README.md`](hosts/sierpinski/README.md) |

---

## Repository Structure

```text
.
├── flake.nix              # Flake inputs and host declarations
├── flake.lock             # Pinned input revisions
├── lib/
│   └── default.nix        # loadHosts: wires NixOS, Disko, Cryostylix, and Home Manager per host
├── hosts/
│   ├── penrose/           # Workstation configuration & Home Manager overrides
│   ├── leng/              # Always-on server, reverse proxy, agenix secrets & services
│   └── sierpinski/        # Ephemeral CUDA/compute node, remote builder & idle poweroff
├── modules/               # Shared baseline defaults & opt-in NixOS/HM modules
│   ├── README.md          # Baseline defaults reference
│   ├── nixos/             # System-wide defaults, Btrfs/Snapper, remote builder client
│   └── homeManager/       # Shared Home Manager defaults (Cryostylix, GTK/Qt)
└── users/
    └── lstr-261/          # Operator account, SSH keys, Fish, Helix, and helper scripts
```

---

## Architecture

Hosts are instantiated in [`flake.nix`](flake.nix) through `loadHosts` in [`lib/default.nix`](lib/default.nix). For each host entry, the loader automatically composes:

1. **System layer**: `hosts/<host>/configuration.nix`, shared defaults from `modules/nixos`, `disko`, `cryostylix`, and `home-manager`.
2. **Operator layer**: `users/<user>` for system accounts and groups.
3. **Home Manager layer**: `users/<user>/home.nix`, `hosts/<host>/home.nix`, and shared defaults from `modules/homeManager`.
4. **Theming**: If `theme` is declared on a host in `flake.nix`, `cryostylix` is enabled with that scheme by default.

All shared defaults live under [`modules/`](modules/README.md) using `lib.mkDefault` so individual hosts can override them cleanly without duplicating boilerplate.

---

## Flake Inputs

| Input | Purpose |
| :--- | :--- |
| `nixpkgs` | `nixos-unstable` package set |
| `home-manager` | Declarative user environment management |
| `disko` | Declarative disk partitioning |
| `cryostylix` | Base16 system and application theming |
| `gj1118-helix` | Custom Helix editor build |
| `zen-browser` | Zen Browser Home Manager module (`penrose`) |
| `artcraft` | Creative & office suite module (`penrose`) |
| `agenix` | Age-encrypted secrets management (`leng`) |
| `copyparty` | File server module (`leng`) |

---

## Standard Operations

The flake is expected at `~/.config/nixos-config` (configured as the default for `nh`).

```sh
# Rebuild and switch the current host
nh os switch

# Check flake evaluation
nix flake check

# Update all flake inputs
nix flake update

# Update only nixpkgs and home-manager
nix flake update nixpkgs home-manager
```

### Remote & Offloaded Builds (`sierpinski`)

```sh
# Wake S-23 Sierpinski over LAN and check status
sierpinski-wake
sierpinski-status

# Build the current host offloaded to sierpinski
nh os switch --build-host lstr-261@sierpinski

# Deploy directly to sierpinski
nh os switch -H sierpinski --target-host lstr-261@sierpinski --build-host lstr-261@sierpinski
```

Common Fish abbreviations (`rb`, `nfu`, `nfc`, `sp`, `spw`, `sps`, `rbs`, `sprb`, etc.) are defined in [`users/lstr-261/home.nix`](users/lstr-261/home.nix).
