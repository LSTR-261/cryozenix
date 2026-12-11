#!/usr/bin/env bash
set -euo pipefail

# ──────────────────────────────────────────────────────────────
# NixOS TUI Installer (Bash + gum)
# ──────────────────────────────────────────────────────────────

FLAKE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=false
SUDO=""
BOOT_MODE="unknown"

# Selected install state
HOST=""
HOST_USERS=()
DISKO_FILE=""
DISKO_MODE="none"     # parameterized | hardcoded | none
DISKO_CURRENT=""      # current device recorded in disko.nix
DISK=""
DISK_FULL=""
DISK_BY_ID=""

# ── CLI Arguments ─────────────────────────────────────────────

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  -t, --dry-run    Simulate the installation without making destructive changes
  -h, --help       Show this help message
EOF
}

ORIG_ARGS=("$@")
while [[ $# -gt 0 ]]; do
  case "$1" in
    -t|--dry-run)
      DRY_RUN=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

# ── Dependency Bootstrap ──────────────────────────────────────

bootstrap_deps() {
  if ! command -v nix &>/dev/null; then
    echo "Error: 'nix' is required to run this installer." >&2
    exit 1
  fi

  local missing_pkgs=()
  command -v gum &>/dev/null || missing_pkgs+=("nixpkgs#gum")
  command -v jq  &>/dev/null || missing_pkgs+=("nixpkgs#jq")

  if [[ ${#missing_pkgs[@]} -gt 0 ]]; then
    echo "Bootstrapping missing tools (${missing_pkgs[*]}) via nix shell..."
    exec nix --experimental-features 'nix-command flakes' \
      shell "${missing_pkgs[@]}" \
      --command bash "$0" "${ORIG_ARGS[@]}"
  fi
}

bootstrap_deps

# ── UI Theme & Helpers ────────────────────────────────────────

# Color palette (ANSI 256)
C_PRIMARY=141   # soft purple
C_ACCENT=81     # cyan
C_OK=78         # green
C_WARN=214      # amber
C_ERR=203       # red
C_MUTED=245     # gray

banner() {
  clear
  local mode_badge=""
  if $DRY_RUN; then
    mode_badge=$'\n'"$(gum style --foreground "$C_WARN" --bold "[ DRY-RUN MODE — no destructive actions ]")"
  fi

  gum style \
    --border double \
    --border-foreground "$C_PRIMARY" \
    --padding "1 4" \
    --margin "1 0" \
    --align center \
    "$(gum style --foreground "$C_PRIMARY" --bold "NixOS TUI Installer")" \
    "$(gum style --foreground "$C_MUTED" "$(basename "$FLAKE_DIR")  •  $FLAKE_DIR")${mode_badge}"
}

step_header() {
  local num="$1"
  local title="$2"
  echo ""
  gum style \
    --foreground "$C_ACCENT" \
    --bold \
    --border normal \
    --border-foreground "$C_MUTED" \
    --padding "0 2" \
    "Step ${num} — ${title}"
  echo ""
}

info() {
  gum style --foreground "$C_ACCENT" "  • $*"
}

ok() {
  gum style --foreground "$C_OK" "  ✔ $*"
}

warn() {
  gum style --foreground "$C_WARN" "  ⚠ $*"
}

error() {
  gum style --foreground "$C_ERR" --bold "  ✘ $*" >&2
}

die() {
  error "$*"
  exit 1
}

run_cmd() {
  if $DRY_RUN; then
    gum style --foreground "$C_MUTED" "  [dry-run] $*"
  else
    "$@"
  fi
}

# Load new-host wizard & template generator
# shellcheck source=templates/wizard.sh
source "$FLAKE_DIR/templates/wizard.sh"

# ── Step 1: Pre-flight Checks ─────────────────────────────────

preflight_checks() {
  step_header "1" "Pre-flight Checks"

  # 1. Privilege check (root or sudo)
  if [[ "$EUID" -eq 0 ]]; then
    SUDO=""
    ok "Running as root"
  elif command -v sudo &>/dev/null; then
    SUDO="sudo"
    ok "sudo available (will elevate for disk & install commands)"
  else
    if $DRY_RUN; then
      warn "Not root and 'sudo' not found (continuing because dry-run is enabled)"
    else
      die "Must run as root or have 'sudo' installed."
    fi
  fi

  # 2. Boot mode check (UEFI vs Legacy BIOS)
  if [[ -d /sys/firmware/efi/efivars ]]; then
    BOOT_MODE="UEFI"
    ok "Boot mode: UEFI"
  else
    BOOT_MODE="BIOS"
    warn "Boot mode: Legacy BIOS (no /sys/firmware/efi/efivars detected)"
  fi

  # 3. Network connectivity check
  local net_ok=false
  if gum spin --spinner dot --title "Checking network connectivity..." -- \
    bash -c 'ping -c1 -W2 1.1.1.1 &>/dev/null || ping -c1 -W2 nixos.org &>/dev/null'; then
    net_ok=true
  fi

  if $net_ok; then
    ok "Network: connected"
  else
    warn "Network: offline (flake evaluation & nixos-install require internet access)"
    if ! $DRY_RUN; then
      if ! gum confirm "No internet connection detected. Continue anyway?"; then
        die "Aborted — please connect to the internet first (e.g. nmtui / iwctl)."
      fi
    fi
  fi

  # 4. Flake sanity check
  if [[ -f "$FLAKE_DIR/flake.nix" ]]; then
    ok "Flake found: $FLAKE_DIR/flake.nix"
  else
    die "No flake.nix found in $FLAKE_DIR"
  fi
}

# ── Step 2: Host Selection ────────────────────────────────────

inspect_host_disko() {
  local host="$1"
  local file="$FLAKE_DIR/hosts/$host/disko.nix"

  if [[ ! -f "$file" ]]; then
    echo "none|"
    return
  fi

  if grep -qE '\bdeviceDisk\b' "$file"; then
    local default_dev
    default_dev=$(grep -oE 'deviceDisk[[:space:]]*\?[[:space:]]*"[^"]+"' "$file" | head -n1 | sed -E 's/.*"([^"]+)"/\1/' || true)
    echo "parameterized|${default_dev:-unknown}"
    return
  fi

  local dev
  dev=$(grep -oE 'device[[:space:]]*=[[:space:]]*"[^"]+"' "$file" | head -n1 | sed -E 's/.*"([^"]+)"/\1/' || true)
  echo "hardcoded|${dev:-unknown}"
}

pick_host() {
  step_header "2" "Host Configuration"

  local mode_choice
  mode_choice=$(gum choose \
    --header "What would you like to do?" \
    --cursor.foreground "$C_PRIMARY" \
    --selected.foreground "$C_ACCENT" \
    "Install an existing host" \
    "Configure a new host") || die "Aborted."

  if [[ "$mode_choice" == "Configure a new host" ]]; then
    run_new_host_wizard
    return
  fi

  local hosts_dir="$FLAKE_DIR/hosts"
  local entries=()

  for dir in "$hosts_dir"/*/; do
    [[ -f "$dir/configuration.nix" ]] || continue
    local name
    name="$(basename "$dir")"

    local meta mode dev label
    meta="$(inspect_host_disko "$name")"
    mode="${meta%%|*}"
    dev="${meta#*|}"

    case "$mode" in
      parameterized) label="disko: $dev (parameterized)" ;;
      hardcoded)     label="disko: $dev" ;;
      none)          label="no disko.nix" ;;
    esac

    entries+=("$(printf '%-14s  %s' "$name" "$label")")
  done

  if [[ ${#entries[@]} -eq 0 ]]; then
    die "No host configurations found in $hosts_dir"
  fi

  local selected
  selected=$(printf '%s\n' "${entries[@]}" \
    | gum choose \
        --header "Choose the target host configuration:" \
        --cursor.foreground "$C_PRIMARY" \
        --selected.foreground "$C_ACCENT") || die "No host selected. Aborting."

  HOST="$(awk '{print $1}' <<< "$selected")"
  DISKO_FILE="$FLAKE_DIR/hosts/$HOST/disko.nix"

  local meta
  meta="$(inspect_host_disko "$HOST")"
  DISKO_MODE="${meta%%|*}"
  DISKO_CURRENT="${meta#*|}"

  ok "Selected host: $HOST (current disko device: ${DISKO_CURRENT:-none})"
}

# ── Step 3: Disk Selection & /dev/disk/by-id Resolution ───────

resolve_disk_by_id() {
  local target_dev="$1"
  local target_real
  target_real="$(readlink -f "$target_dev" 2>/dev/null || echo "$target_dev")"

  local preferred=""
  local fallback=""

  if [[ -d /dev/disk/by-id ]]; then
    for link in /dev/disk/by-id/*; do
      [[ -L "$link" ]] || continue
      local name
      name="$(basename "$link")"
      # Skip partition symlinks
      [[ "$name" == *-part* ]] && continue

      local link_real
      link_real="$(readlink -f "$link" 2>/dev/null || true)"
      if [[ "$link_real" == "$target_real" ]]; then
        # Prefer human-readable hardware IDs over wwn-* / nvme-eui.*
        if [[ "$name" != wwn-* && "$name" != nvme-eui.* ]]; then
          preferred="$link"
          break
        elif [[ -z "$fallback" ]]; then
          fallback="$link"
        fi
      fi
    done
  fi

  if [[ -n "$preferred" ]]; then
    echo "$preferred"
  elif [[ -n "$fallback" ]]; then
    echo "$fallback"
  else
    echo "$target_dev"
  fi
}

update_disko_device() {
  if [[ "$DISKO_MODE" == "none" || "$DISKO_MODE" == "generated" || ! -f "$DISKO_FILE" ]]; then
    return
  fi

  if [[ "$DISKO_CURRENT" == "$DISK_BY_ID" ]]; then
    ok "hosts/$HOST/disko.nix already points to $DISK_BY_ID"
    return
  fi

  if $DRY_RUN; then
    gum style --foreground "$C_MUTED" \
      "  [dry-run] Update hosts/$HOST/disko.nix: '$DISKO_CURRENT' -> '$DISK_BY_ID'"
    return
  fi

  if [[ "$DISKO_MODE" == "parameterized" ]]; then
    sed -i -E "s|(deviceDisk[[:space:]]*\?[[:space:]]*\")[^\"]+(\")|\1${DISK_BY_ID}\2|" "$DISKO_FILE"
  else
    sed -i -E "s|(device[[:space:]]*=[[:space:]]*\")[^\"]+(\";)|\1${DISK_BY_ID}\2|" "$DISKO_FILE"
  fi

  ok "Updated hosts/$HOST/disko.nix -> $DISK_BY_ID"
}

pick_disk() {
  step_header "3" "Target Disk"

  if [[ "$DISKO_MODE" == "none" ]]; then
    warn "No disko.nix found for '$HOST' — skipping disk selection."
    return
  fi

  info "Current device in hosts/$HOST/disko.nix: $DISKO_CURRENT"
  info "Scanning available disks..."
  echo ""

  local disks
  disks=$(lsblk -dpno NAME,SIZE,MODEL,TRAN 2>/dev/null \
    | grep -E '^/dev/(sd|nvme|vd|mmc)' || true)

  if [[ -z "$disks" ]]; then
    die "No installable disks found (/dev/sd*, /dev/nvme*, /dev/vd*, /dev/mmc*)."
  fi

  local selected
  selected=$(printf '%s\n' "$disks" \
    | gum choose \
        --header "Select target disk for '$HOST':" \
        --cursor.foreground "$C_PRIMARY" \
        --selected.foreground "$C_ACCENT") || die "No disk selected. Aborting."

  DISK_FULL="$(awk '{print $1}' <<< "$selected")"
  DISK="$(basename "$DISK_FULL")"
  DISK_BY_ID="$(resolve_disk_by_id "$DISK_FULL")"

  ok "Selected disk: $DISK_FULL"
  if [[ "$DISK_BY_ID" == /dev/disk/by-id/* ]]; then
    ok "Resolved by-id: $DISK_BY_ID"
  else
    warn "No /dev/disk/by-id symlink found for $DISK_FULL — falling back to $DISK_BY_ID"
  fi

  echo ""
  local warn_suffix=""
  $DRY_RUN && warn_suffix=$'\n'"(Dry-run mode: no files or disks will be modified)"

  gum style \
    --border rounded \
    --border-foreground "$C_ERR" \
    --foreground "$C_ERR" \
    --bold \
    --padding "0 2" \
    --margin "0 2" \
    "⚠  DESTRUCTIVE ACTION" \
    "Target: ${DISK_BY_ID}" \
    "All data on ${DISK_FULL} will be permanently erased!${warn_suffix}"

  echo ""
  if ! gum confirm --default=false \
    --prompt.foreground "$C_WARN" \
    "Update hosts/$HOST/disko.nix and partition $DISK_FULL?"; then
    die "Aborted by user."
  fi
}

# ── Step 4: Installation Summary ──────────────────────────────

show_summary() {
  step_header "4" "Installation Summary"

  local mode_label="LIVE INSTALL"
  $DRY_RUN && mode_label="DRY-RUN (no changes)"

  local disko_label="skipped (no disko.nix)"
  if [[ "$DISKO_MODE" != "none" ]]; then
    disko_label="hosts/$HOST/disko.nix"
  fi

  local card
  if $IS_NEW_HOST; then
    local desktop_label="none (headless server)"
    if [[ "$NEW_HOST_DESKTOP_TYPE" == "de" ]]; then
      desktop_label="$NEW_HOST_DESKTOP (DE)"
    elif [[ "$NEW_HOST_DESKTOP_TYPE" == "wm" ]]; then
      desktop_label="$NEW_HOST_DESKTOP (WM, shell: $NEW_HOST_WM_SHELL)"
    fi

    card="$(printf '%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s' \
      "Mode:"       "$mode_label" \
      "Host:"       "$HOST (NEW)" \
      "Users:"      "${HOST_USERS[*]}" \
      "Theme:"      "$NEW_HOST_THEME" \
      "Mono Font:"  "${NEW_HOST_MONO_NAME:-default}" \
      "Timezone:"   "$NEW_HOST_TIMEZONE" \
      "Locale:"     "$NEW_HOST_LOCALE" \
      "Keyboard:"   "$NEW_HOST_KB_LAYOUT" \
      "Desktop:"    "$desktop_label" \
      "Filesystem:" "$NEW_HOST_FS" \
      "Boot Mode:"  "$BOOT_MODE" \
      "Disk:"       "${DISK_FULL:-n/a}" \
      "Disk by-id:" "${DISK_BY_ID:-n/a}" \
      "Flake:"      "$FLAKE_DIR#$HOST")"
  else
    card="$(printf '%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s\n%-13s %s' \
      "Mode:"       "$mode_label" \
      "Host:"       "$HOST" \
      "Boot Mode:"  "$BOOT_MODE" \
      "Disk:"       "${DISK_FULL:-n/a}" \
      "Disk by-id:" "${DISK_BY_ID:-n/a}" \
      "Disko:"      "$disko_label" \
      "Flake:"      "$FLAKE_DIR#$HOST")"
  fi

  gum style \
    --border double \
    --border-foreground "$C_PRIMARY" \
    --padding "1 3" \
    --margin "0 2" \
    "$card"

  echo ""
  if ! gum confirm --default=false \
    --prompt.foreground "$C_ACCENT" \
    "Proceed with installation?"; then
    die "Aborted by user."
  fi
}

# ── Step 5: Disko Partitioning ────────────────────────────────

run_disko() {
  step_header "5" "Partition & Format Disk (Disko)"

  if [[ "$DISKO_MODE" == "none" ]]; then
    warn "No disko.nix for '$HOST' — skipping partitioning."
    return
  fi

  update_disko_device

  info "Running disko on $DISK_BY_ID..."
  echo ""

  local disko_cmd=(
    ${SUDO:+$SUDO}
    nix --experimental-features 'nix-command flakes'
    run github:nix-community/disko --
    --mode disko
  )

  if [[ "$DISKO_MODE" == "parameterized" ]]; then
    disko_cmd+=(--arg deviceDisk "\"$DISK_BY_ID\"")
  fi

  disko_cmd+=("$DISKO_FILE")

  run_cmd "${disko_cmd[@]}"

  if ! $DRY_RUN; then
    if mountpoint -q /mnt; then
      ok "Disk partitioned and mounted at /mnt"
    else
      die "Disko finished, but /mnt is not mounted. Please check the output above."
    fi
  else
    ok "Disko step simulated."
  fi
}

# ── Step 6: Hardware Configuration & NixOS Installation ───────

generate_hardware_config() {
  local hw_file="$FLAKE_DIR/hosts/$HOST/hardware-configuration.nix"
  if ! $IS_NEW_HOST && [[ ! -f "$hw_file" ]]; then
    return 0
  fi

  info "Generating hardware configuration for '$HOST'..."
  if $DRY_RUN; then
    gum style --foreground "$C_MUTED" \
      "  [dry-run] ${SUDO:+$SUDO }nixos-generate-config --no-filesystems --root /mnt --show-hardware-config > $hw_file"
    return 0
  fi

  local tmp_hw
  tmp_hw="$(mktemp)"
  ${SUDO:+$SUDO} nixos-generate-config --no-filesystems --root /mnt --show-hardware-config > "$tmp_hw"
  mv "$tmp_hw" "$hw_file"
  ok "Generated hosts/$HOST/hardware-configuration.nix"
}

run_install() {
  step_header "6" "Install NixOS"

  generate_hardware_config

  info "Running nixos-install for flake: $FLAKE_DIR#$HOST"
  echo ""

  run_cmd ${SUDO:+$SUDO} nixos-install \
    --flake "$FLAKE_DIR#$HOST" \
    --no-root-passwd \
    --show-trace

  ok "NixOS installation complete."
}

# ── Step 7: Copy Config Repo to Configured Users ──────────────

resolve_host_users() {
  if $IS_NEW_HOST && [[ ${#HOST_USERS[@]} -gt 0 ]]; then
    return
  fi

  HOST_USERS=()

  local eval_users=""
  eval_users=$(nix --experimental-features 'nix-command flakes' \
    eval --json "$FLAKE_DIR#nixosConfigurations.$HOST.config.home-manager.users" \
    --apply builtins.attrNames 2>/dev/null \
    | jq -r '.[]' 2>/dev/null || true)

  if [[ -n "$eval_users" ]]; then
    while IFS= read -r u; do
      [[ -n "$u" ]] && HOST_USERS+=("$u")
    done <<< "$eval_users"
    return
  fi

  # Fallback: scan users/*/default.nix or user.nix if flake eval wasn't available
  if [[ -d "$FLAKE_DIR/users" ]]; then
    for userdir in "$FLAKE_DIR/users"/*/; do
      [[ -f "$userdir/default.nix" || -f "$userdir/user.nix" ]] || continue
      HOST_USERS+=("$(basename "$userdir")")
    done
  fi
}

prune_repo_to_host() {
  local repo_dir="$1"

  if $DRY_RUN; then
    gum style --foreground "$C_MUTED" \
      "  [dry-run] Prune $repo_dir to keep only host '$HOST' and users (${HOST_USERS[*]})"
    return 0
  fi

  # Remove other host directories
  for dir in "$repo_dir"/hosts/*/; do
    [[ -d "$dir" ]] || continue
    local h
    h="$(basename "$dir")"
    if [[ "$h" != "$HOST" ]]; then
      ${SUDO:+$SUDO} rm -rf "$dir"
    fi
  done

  # Remove other user directories
  for dir in "$repo_dir"/users/*/; do
    [[ -d "$dir" ]] || continue
    local u keep=false
    u="$(basename "$dir")"
    for allowed in "${HOST_USERS[@]}"; do
      [[ "$u" == "$allowed" ]] && keep=true && break
    done
    if ! $keep; then
      ${SUDO:+$SUDO} rm -rf "$dir"
    fi
  done

  # Prune other host blocks from flake.nix
  local flake_file="$repo_dir/flake.nix"
  if [[ -f "$flake_file" ]]; then
    local tmp_flake
    tmp_flake="$(mktemp)"
    awk -v keep="$HOST" '
      /loadHosts \{/ { in_hosts = 1; print; next }
      in_hosts && /^    \};/ { in_hosts = 0; print; next }
      in_hosts && !skip && /^      [A-Za-z0-9_-]+ = \{/ {
        name = $1
        if (name != keep) { skip = 1; next }
      }
      skip && /^      \};/ { skip = 0; next }
      !skip { print }
    ' "$flake_file" > "$tmp_flake"
    ${SUDO:+$SUDO} cp "$tmp_flake" "$flake_file"
    rm -f "$tmp_flake"
  fi
}

copy_config_to_users() {
  step_header "7" "Copy NixOS Config to Users"

  info "Resolving configured users for '$HOST'..."
  resolve_host_users

  if [[ ${#HOST_USERS[@]} -eq 0 ]]; then
    warn "No configured users found for '$HOST' — skipping config copy."
    return
  fi

  ok "Configured users: ${HOST_USERS[*]}"

  local prune_others=false
  echo ""
  if gum confirm --default=false \
    "Remove other hosts & users from the copied config (keep only '$HOST' and '${HOST_USERS[*]}')?"; then
    prune_others=true
  fi

  for user in "${HOST_USERS[@]}"; do
    local target_config_dir="/mnt/home/$user/.config"
    local target_repo_dir="$target_config_dir/nixos-config"

    info "Copying repo to /home/$user/.config/nixos-config..."
    run_cmd ${SUDO:+$SUDO} mkdir -p "$target_repo_dir"
    run_cmd ${SUDO:+$SUDO} cp -a "$FLAKE_DIR/." "$target_repo_dir/"

    if $prune_others; then
      prune_repo_to_host "$target_repo_dir"
      ok "Pruned other hosts & users from /home/$user/.config/nixos-config"
    fi

    run_cmd ${SUDO:+$SUDO} nixos-enter --root /mnt -- \
      bash -c "chown -R '$user':\$(id -gn '$user') '/home/$user/.config'"

    ok "Copied config for '$user' -> /home/$user/.config/nixos-config"
  done
}

# ── Step 8: Set Passwords ─────────────────────────────────────

set_user_password() {
  local target_user="$1"

  if $DRY_RUN; then
    gum style --foreground "$C_MUTED" \
      "  [dry-run] ${SUDO:+$SUDO }nixos-enter --root /mnt -- passwd $target_user"
    return
  fi

  info "Setting password for '$target_user'..."
  while ! ${SUDO:+$SUDO} nixos-enter --root /mnt -- passwd "$target_user"; do
    warn "Password update failed for '$target_user'."
    if ! gum confirm "Retry setting password for '$target_user'?"; then
      warn "Skipped password for '$target_user'."
      return
    fi
  done
  ok "Password set for '$target_user'."
}

set_passwords() {
  step_header "8" "Set Passwords"

  if gum confirm --default=false "Set a password for 'root'?"; then
    set_user_password "root"
  else
    info "Leaving 'root' password unset (locked)."
  fi

  if [[ ${#HOST_USERS[@]} -eq 0 ]]; then
    warn "No configured users to set passwords for."
    return
  fi

  for user in "${HOST_USERS[@]}"; do
    echo ""
    set_user_password "$user"
  done
}

# ── Step 9: Finish & Reboot ───────────────────────────────────

finish_and_reboot() {
  echo ""
  local summary_lines
  summary_lines="$(printf 'Host:    %s\nDisk:    %s\nUsers:   %s' \
    "$HOST" \
    "${DISK_BY_ID:-n/a}" \
    "${HOST_USERS[*]:-none}")"

  local title="NixOS Installation Complete!"
  $DRY_RUN && title="Dry-Run Complete! (No changes were made)"

  gum style \
    --border double \
    --border-foreground "$C_OK" \
    --padding "1 4" \
    --margin "1 0" \
    "$(gum style --foreground "$C_OK" --bold "$title")" \
    "" \
    "$summary_lines"

  echo ""
  if gum confirm --default=false \
    --prompt.foreground "$C_ACCENT" \
    "Reboot now?"; then
    run_cmd ${SUDO:+$SUDO} reboot
  else
    info "Reboot skipped. Run 'sudo reboot' when you're ready."
  fi
}

# ── Main ──────────────────────────────────────────────────────

main() {
  banner
  preflight_checks
  pick_host
  pick_disk
  show_summary
  generate_new_host_files
  run_disko
  run_install
  copy_config_to_users
  set_passwords
  finish_and_reboot
}

main
