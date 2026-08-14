#!/usr/bin/env bash
set -euo pipefail

# ──────────────────────────────────────────────
# NixOS install script — keyboard-navigatable
# ──────────────────────────────────────────────

FLAKE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FLAKE_REF="."
DRY_RUN=false

HEADER="
╔══════════════════════════════════════════╗
║         NixOS Installer                 ║
║         $(basename "$FLAKE_DIR")                  ║
╚══════════════════════════════════════════╝
"

# ── Option parsing ─────────────────────────

while getopts ":t" opt; do
  case $opt in
    t)
      DRY_RUN=true
      ;;
    \?)
      echo "Usage: $0 [-t]"
      echo "  -t    Dry-run / test mode (verbose, no destructive actions)"
      exit 1
      ;;
  esac
done
shift $((OPTIND - 1))

# ── Sanity checks ──────────────────────────

check_deps() {
  local missing=()
  for cmd in nix fzf; do
    if ! command -v "$cmd" &>/dev/null; then
      missing+=("$cmd")
    fi
  done

  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "Missing dependencies: ${missing[*]}"
    echo "Running inside a Nix shell to provide them..."
    sudo nix --experimental-features 'nix-command flakes' shell nixpkgs#fzf --command bash "$0" "$@"
    exit $?
  fi
}

check_deps "$@"

# ── Helpers ────────────────────────────────

info()   { echo -e "\e[34m•\e[0m $*"; }
warn()   { echo -e "\e[33m⚠\e[0m $*"; }
error()  { echo -e "\e[31m✘\e[0m $*"; }
ok()     { echo -e "\e[32m✔\e[0m $*"; }
debug()  { $DRY_RUN && echo -e "\e[90m┊ $*\e[0m" || true; }

die() {
  error "$*"
  exit 1
}

confirm() {
  local prompt="${1:-Continue?}"
  if $DRY_RUN; then
    echo ""
    warn "Dry-run — skipping confirmation prompt."
    return 0
  fi
  echo ""
  read -r -p "  $prompt [y/N] " reply
  [[ "$reply" =~ ^[Yy]$ ]]
}

run_or_dry() {
  if $DRY_RUN; then
    echo -e "\e[90m  [DRY-RUN] $\e[0m \e[97m$*\e[0m"
  else
    debug "Running: $*"
    "$@"
  fi
}

# ── Step 1: Pick disk ─────────────────────

pick_disk() {
  echo "$HEADER"
  info "Scanning available disks..."
  echo ""

  local disks
  disks=$(lsblk -dpno NAME,SIZE,MODEL 2>/dev/null | grep -E '^/dev/(sd|nvme|vd|mmc)')

  if [[ -z "$disks" ]]; then
    die "No disks found."
  fi

  local selected
  selected=$(echo "$disks" \
    | fzf --header="Select target disk (↑↓ to move, Enter to confirm)" \
          --prompt="Disk > " \
          --height=10 \
          --layout=reverse \
          --with-nth=1.. \
          --bind 'enter:accept' \
    | awk '{print $1}')

  if [[ -z "$selected" ]]; then
    die "No disk selected. Aborting."
  fi

  DISK=$(basename "$selected")
  DISK_FULL="$selected"

  debug "Selected disk: $DISK_FULL"

  echo ""
  warn "═══ DESTRUCTIVE ACTION ═══"
  warn "Target disk: $DISK_FULL"
  warn "All data on $DISK_FULL will be erased!"
  echo ""

  if ! confirm "Type 'yes' to continue"; then
    die "Aborted by user."
  fi
}

# ── Step 2: Pick host config ──────────────

pick_host() {
  local hosts_dir="$FLAKE_DIR/hosts"
  local hosts=()
  for d in "$hosts_dir"/*/; do
    hosts+=("$(basename "$d")")
  done

  if [[ ${#hosts[@]} -eq 0 ]]; then
    die "No host configurations found in $hosts_dir"
  fi

  if [[ ${#hosts[@]} -eq 1 ]]; then
    HOST="${hosts[0]}"
    info "Using only available host: $HOST"
    debug "Host: $HOST"
    return
  fi

  local selected
  selected=$(printf '%s\n' "${hosts[@]}" \
    | fzf --header="Select host configuration" \
          --prompt="Host > " \
          --height=10 \
          --layout=reverse \
          --bind 'enter:accept')

  if [[ -z "$selected" ]]; then
    die "No host selected. Aborting."
  fi

  HOST="$selected"
}

# ── Step 3: Run disko ─────────────────────

run_disko() {
  info "Partitioning and formatting $DISK_FULL with disko..."
  if ! confirm "Proceed with disk formatting?"; then
    die "Aborted."
  fi

  run_or_dry sudo nix --experimental-features 'nix-command flakes' \
    run github:nix-community/disko -- \
    --mode disko \
    --arg deviceDisk "\"$DISK\"" \
    "$FLAKE_DIR/hosts/$HOST/disko.nix"

  ok "Disk partitioning complete."
}

# ── Step 4: Mount check & nixos-install ──

run_install() {
  info "Running nixos-install with flake:$FLAKE_REF#$HOST"

  run_or_dry sudo nixos-install \
    --flake "$FLAKE_REF#$HOST" \
    --no-root-passwd \
    --show-trace

  ok "NixOS installation complete."
}

# ── Step 5: Set password ──────────────────

set_password() {
  echo ""
  info "Setting user password(s)..."

  if $DRY_RUN; then
    debug "Skipping interactive password prompts in dry-run mode."
    local users_dir="$FLAKE_DIR/users"
    if [[ -d "$users_dir" ]]; then
      for userdir in "$users_dir"/*/; do
        debug "Would set password for: $(basename "$userdir")"
      done
    fi
    return
  fi

  run_or_dry sudo nixos-enter -- bash -c 'passwd'
  echo ""

  local users_dir="$FLAKE_DIR/users"
  if [[ -d "$users_dir" ]]; then
    for userdir in "$users_dir"/*/; do
      local user
      user=$(basename "$userdir")
      if [[ -f "$userdir/default.nix" ]]; then
        echo ""
        info "Setting password for '$user'..."
        run_or_dry sudo nixos-enter -- bash -c "passwd $user" || true
      fi
    done
  fi
}

# ── Main ──────────────────────────────────

main() {
  pick_disk
  pick_host

  echo ""
  echo "╔══════════════════════════════════════════╗"
  echo "║  Ready to install                        ║"
  echo "║  Disk:   $DISK_FULL"
  echo "║  Host:   $HOST"
  echo "║  Flake:  $FLAKE_DIR"
  echo "╚══════════════════════════════════════════╝"
  echo ""

  if ! confirm "Start installation?"; then
    die "Aborted."
  fi

  run_disko
  run_install
  set_password

  echo ""
  ok "Installation complete! You can now reboot."
  ok "Run: sudo reboot"
}

main "$@"
