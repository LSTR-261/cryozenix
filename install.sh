#!/usr/bin/env bash
set -Eeuo pipefail

# ──────────────────────────────────────────────────────────────
# AEON // SYSTEMPROVISIONIERUNG — DOK-NR. INST-261 (Bash + gum)
# ──────────────────────────────────────────────────────────────

FLAKE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="$FLAKE_DIR"     # where config edits happen (a scratch copy in dry-run)
SCRATCH_DIR=""
SUDO=""
BOOT_MODE="unknown"
SYSTEM_ARCH="x86_64-linux"
LOG_FILE="/tmp/nixos-install-$(date +%Y%m%d-%H%M%S).log"
LUKS_KEY_FILE="/tmp/disko-luks.key"
CURRENT_STEP="startup"
STEP_NUM=0
SYSTEM_TOPLEVEL=""        # set when the system closure was pre-built

# CLI options
DRY_RUN=false
ASSUME_YES=false
PREBUILD="ask"            # ask | yes
SKIP_PASSWORDS=false
AUTO_REBOOT=false
ARG_HOST=""
ARG_DISK=""

# Selected install state
HOST=""
HOST_USERS=()
DISKO_FILE=""
DISKO_MODE="none"         # parameterized | hardcoded | generated | none
DISKO_CURRENT=""          # current device recorded in disko.nix
DISKO_DISK_COUNT=0
DISK=""
DISK_FULL=""
DISK_BY_ID=""

# ── CLI Arguments ─────────────────────────────────────────────

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  -t, --dry-run        Simulate the installation without making destructive changes
                       (config edits are applied to a scratch copy and evaluated)
  -H, --host NAME      Install the existing host NAME (skips the host menu)
  -d, --disk DEVICE    Install to DEVICE, e.g. /dev/nvme0n1 (skips the disk menu)
  -y, --yes            Auto-confirm all prompts, INCLUDING ERASING THE DISK
  -b, --prebuild       Build the full system before partitioning the disk
      --no-passwords   Skip the password step (for fully unattended installs)
      --reboot         Reboot automatically when the installation finishes
  -h, --help           Show this help message

Unattended example:
  $(basename "$0") --host penrose --disk /dev/nvme0n1 --yes --no-passwords --reboot
EOF
}

need_value() {
  if [[ $# -lt 2 || -z "$2" || "$2" == -* ]]; then
    echo "Option $1 requires a value" >&2
    usage >&2
    exit 1
  fi
}

ORIG_ARGS=("$@")
while [[ $# -gt 0 ]]; do
  case "$1" in
    -t|--dry-run)   DRY_RUN=true; shift ;;
    -H|--host)      need_value "$@"; ARG_HOST="$2"; shift 2 ;;
    --host=*)       ARG_HOST="${1#*=}"; shift ;;
    -d|--disk)      need_value "$@"; ARG_DISK="$2"; shift 2 ;;
    --disk=*)       ARG_DISK="${1#*=}"; shift ;;
    -y|--yes)       ASSUME_YES=true; shift ;;
    -b|--prebuild)  PREBUILD="yes"; shift ;;
    --no-passwords) SKIP_PASSWORDS=true; shift ;;
    --reboot)       AUTO_REBOOT=true; shift ;;
    -h|--help)      usage; exit 0 ;;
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
  command -v gum  &>/dev/null || missing_pkgs+=("nixpkgs#gum")
  command -v jq   &>/dev/null || missing_pkgs+=("nixpkgs#jq")
  command -v curl &>/dev/null || missing_pkgs+=("nixpkgs#curl")
  command -v git  &>/dev/null || missing_pkgs+=("nixpkgs#git")

  if [[ ${#missing_pkgs[@]} -gt 0 ]]; then
    echo "Bootstrapping missing tools (${missing_pkgs[*]}) via nix shell..."
    exec nix --experimental-features 'nix-command flakes' \
      shell "${missing_pkgs[@]}" \
      --command bash "$0" "${ORIG_ARGS[@]}"
  fi
}

bootstrap_deps

# ── UI Theme & Helpers (SIGNALIS // AEON Palette) ───────────

# Color palette (ANSI 256 — Obsidian CRT, Replika Vermilion, Signal Amber)
C_PRIMARY=196   # AEON vermilion (#ef3e29)
C_ACCENT=214    # signal amber (#f6a832)
C_OK=43         # phosphor teal-green (online / nominal)
C_WARN=214      # signal amber
C_ERR=196       # AEON vermilion
C_MUTED=244     # steel gray
C_BORDER=239    # dark CRT hairline

NIX=(nix --experimental-features 'nix-command flakes')

: >"$LOG_FILE"

log_line() {
  printf '[%s] %s\n' "$(date +%T)" "$*" >>"$LOG_FILE"
}

banner() {
  [[ -t 1 ]] && clear || true
  local mode_badge=""
  if $DRY_RUN; then
    mode_badge=$'\n'"$(gum style --foreground "$C_WARN" --bold "[ SIMULATIONSMODUS // DRY-RUN — NO DESTRUCTIVE ACTIONS ]")"
  fi
  if $ASSUME_YES; then
    mode_badge+=$'\n'"$(gum style --foreground "$C_ERR" --bold "[ AUTONOMER MODUS // --yes — ALL PROMPTS AUTO-CONFIRMED ]")"
  fi

  gum style \
    --border double \
    --border-foreground "$C_PRIMARY" \
    --padding "1 4" \
    --margin "1 0" \
    --align center \
    "$(gum style --foreground "$C_PRIMARY" --bold "AEON // SYSTEMPROVISIONIERUNG")" \
    "$(gum style --foreground "$C_MUTED" "DOK-NR. INST-261  •  FREIGABE: REPLIKA-T")" \
    "$(gum style --foreground "$C_MUTED" "$(basename "$FLAKE_DIR")  •  $FLAKE_DIR")${mode_badge}"
}

step_header() {
  local title="$1"
  STEP_NUM=$((STEP_NUM + 1))
  CURRENT_STEP="$title"
  local num_str
  printf -v num_str '%02d' "$STEP_NUM"
  log_line "==== < ${num_str} > ${title} ===="
  echo ""
  gum style \
    --foreground "$C_PRIMARY" \
    --bold \
    --border normal \
    --border-foreground "$C_BORDER" \
    --padding "0 2" \
    "< ${num_str} > ${title^^}"
  echo ""
}

info()  { log_line "INFO  $*"; gum style --foreground "$C_ACCENT" "  ▸ $*"; }
ok()    { log_line "OK    $*"; gum style --foreground "$C_OK" "  ● $*"; }
warn()  { log_line "WARN  $*"; gum style --foreground "$C_WARN" "  ▲ $*"; }
muted() { log_line "      $*"; gum style --foreground "$C_MUTED" "    $*"; }
error() { log_line "ERROR $*"; gum style --foreground "$C_ERR" --bold "  ■ $*" >&2; }

die() {
  error "$*"
  exit 1
}

# ask <auto-answer yes|no> <prompt> [gum confirm args...]
# With --yes the auto-answer is used instead of prompting.
ask() {
  local auto="$1" prompt="$2"
  shift 2
  if $ASSUME_YES; then
    info "$prompt → $auto (--yes)"
    [[ "$auto" == "yes" ]]
    return
  fi
  gum confirm "$@" "$prompt"
}

# Run a command with sudo when not root
as_root() {
  if [[ -n "$SUDO" ]]; then
    "$SUDO" "$@"
  else
    "$@"
  fi
}

print_cmd() {
  local rendered
  rendered="$(printf '%q ' "$@")"
  printf '%s' "${rendered% }"
}

# Run a command, or print it in dry-run mode
run_cmd() {
  if $DRY_RUN; then
    muted "[dry-run] $(print_cmd "$@")"
  else
    log_line "RUN   $(print_cmd "$@")"
    "$@"
  fi
}

# Always run a command, mirroring its output into the log file
log_exec() {
  log_line "RUN   $(print_cmd "$@")"
  "$@" 2>&1 | tee -a "$LOG_FILE"
}

# Like log_exec, but only prints the command in dry-run mode
run_logged() {
  if $DRY_RUN; then
    muted "[dry-run] $(print_cmd "$@")"
  else
    log_exec "$@"
  fi
}

# run_with_recovery <description> <cmd...>
# Runs a long command; on failure offers retry / debug shell / abort.
run_with_recovery() {
  local desc="$1"
  shift
  while ! run_logged "$@"; do
    error "$desc failed. Full log: $LOG_FILE"
    $ASSUME_YES && die "$desc failed (non-interactive mode)."
    recovery_menu "$desc"
  done
}

# Returns when the user picks "Retry"; dies on "Abort".
recovery_menu() {
  local desc="$1" choice
  while true; do
    choice=$(gum choose \
      --header "$desc failed — what would you like to do?" \
      --cursor.foreground "$C_PRIMARY" \
      "Retry" \
      "Open a shell to investigate (type 'exit' to come back)" \
      "Abort") || die "Aborted."
    case "$choice" in
      Retry) return 0 ;;
      Open*)
        info "Starting a shell. Type 'exit' to return to the installer."
        (cd "$WORK_DIR" && bash -i) || true
        ;;
      *) die "Aborted after $desc failure." ;;
    esac
  done
}

# spin_capture <outfile> <title> <cmd...>: run with a spinner, output -> outfile
spin_capture() {
  local out="$1" title="$2"
  shift 2
  log_line "RUN   $(print_cmd "$@")"
  if [[ -t 1 ]]; then
    # shellcheck disable=SC2016
    gum spin --spinner dot --title "$title" -- bash -c '"$@" >"$0" 2>&1' "$out" "$@"
  else
    "$@" >"$out" 2>&1
  fi
}

in_array() {
  local needle="$1" item
  shift
  for item in "$@"; do
    [[ "$item" == "$needle" ]] && return 0
  done
  return 1
}

# ── Error Handling & Cleanup ──────────────────────────────────

on_error() {
  local status=$? line="$1" cmd="$2"
  # Only report from the main shell, not from subshells / substitutions
  [[ "$BASHPID" == "$$" ]] || return "$status"
  trap - ERR
  error "Failed during '${CURRENT_STEP}' (line ${line}, exit ${status}): ${cmd}"
  error "Full log: $LOG_FILE"
}

save_log_to_target() {
  $DRY_RUN && return 0
  mountpoint -q /mnt 2>/dev/null || return 0
  as_root mkdir -p /mnt/var/log 2>/dev/null || return 0
  as_root cp "$LOG_FILE" /mnt/var/log/nixos-install.log 2>/dev/null || return 0
}

cleanup() {
  local status=$?
  if [[ -f "$LUKS_KEY_FILE" ]]; then
    shred -u "$LUKS_KEY_FILE" 2>/dev/null || rm -f "$LUKS_KEY_FILE" || true
  fi
  if [[ -n "$SCRATCH_DIR" && -d "$SCRATCH_DIR" ]]; then
    rm -rf "$SCRATCH_DIR" || true
  fi
  if [[ $status -ne 0 ]]; then
    save_log_to_target || true
    echo "" >&2
    echo "Installer exited with status $status. Log: $LOG_FILE" >&2
  fi
}

trap 'on_error $LINENO "$BASH_COMMAND"' ERR
trap cleanup EXIT

# Load new-host wizard & template generator
# shellcheck source=templates/wizard.sh
source "$FLAKE_DIR/templates/wizard.sh"

# ── Pre-flight Checks ─────────────────────────────────────────

detect_arch() {
  case "$(uname -m)" in
    x86_64)        SYSTEM_ARCH="x86_64-linux" ;;
    aarch64|arm64) SYSTEM_ARCH="aarch64-linux" ;;
    *) die "Unsupported CPU architecture: $(uname -m)" ;;
  esac
  NEW_HOST_SYSTEM="$SYSTEM_ARCH"
}

check_network() {
  local title="Checking network connectivity..."
  local cmd=()
  if command -v curl &>/dev/null; then
    cmd=(curl -fsS --max-time 8 -o /dev/null https://cache.nixos.org/nix-cache-info)
  else
    cmd=(bash -c 'ping -c1 -W2 1.1.1.1 &>/dev/null || ping -c1 -W2 nixos.org &>/dev/null')
  fi
  if [[ -t 1 ]]; then
    gum spin --spinner dot --title "$title" -- "${cmd[@]}"
  else
    "${cmd[@]}"
  fi
}

preflight_checks() {
  step_header "VORPRÜFUNG // Pre-flight Checks"
  log_line "Arguments: ${ORIG_ARGS[*]:-none}"

  # 0. Interactive terminal (gum needs one unless --yes)
  if ! [[ -t 0 && -t 1 ]] && ! $ASSUME_YES; then
    die "No interactive terminal. Run from a TTY or use --yes with --host/--disk."
  fi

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

  # 2. Architecture & boot mode (UEFI vs Legacy BIOS)
  detect_arch
  ok "Architecture: $SYSTEM_ARCH"

  if [[ -d /sys/firmware/efi/efivars ]]; then
    BOOT_MODE="UEFI"
    ok "Boot mode: UEFI"
  else
    BOOT_MODE="BIOS"
    warn "Boot mode: Legacy BIOS (no /sys/firmware/efi/efivars detected)"
  fi

  # 3. Memory (relevant for pre-building on a live ISO)
  local mem_kb
  mem_kb=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)
  info "Available memory: $((mem_kb / 1024 / 1024)) GiB"

  # 4. Network connectivity check (HTTPS — ICMP is often blocked)
  if check_network; then
    ok "Network: connected (cache.nixos.org reachable)"
  else
    warn "Network: cache.nixos.org unreachable (flake evaluation & nixos-install need internet)"
    if ! $DRY_RUN; then
      if ! ask no "No internet connection detected. Continue anyway?"; then
        die "Aborted — please connect to the internet first (e.g. nmtui / iwctl)."
      fi
    fi
  fi

  # 5. Flake sanity check
  if [[ -f "$FLAKE_DIR/flake.nix" ]]; then
    ok "Flake found: $FLAKE_DIR/flake.nix"
  else
    die "No flake.nix found in $FLAKE_DIR"
  fi

  info "Logging to $LOG_FILE"
}

# ── Host Selection ────────────────────────────────────────────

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

set_host_disko_meta() {
  local meta
  meta="$(inspect_host_disko "$HOST")"
  DISKO_MODE="${meta%%|*}"
  DISKO_CURRENT="${meta#*|}"
  DISKO_FILE="$FLAKE_DIR/hosts/$HOST/disko.nix"
  DISKO_DISK_COUNT=0
  if [[ -f "$DISKO_FILE" ]]; then
    DISKO_DISK_COUNT=$(grep -cE 'type[[:space:]]*=[[:space:]]*"disk"' "$DISKO_FILE" || true)
  fi
}

pick_host() {
  step_header "EINHEIT // Host Configuration"

  if [[ -n "$ARG_HOST" ]]; then
    [[ -f "$FLAKE_DIR/hosts/$ARG_HOST/configuration.nix" ]] \
      || die "--host '$ARG_HOST' not found (expected hosts/$ARG_HOST/configuration.nix)"
    HOST="$ARG_HOST"
    set_host_disko_meta
    ok "Selected host: $HOST (from --host; disko device: ${DISKO_CURRENT:-none})"
    return
  fi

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
      *)             label="no disko.nix" ;;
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
  set_host_disko_meta

  ok "Selected host: $HOST (current disko device: ${DISKO_CURRENT:-none})"
}

# ── Target Disk ───────────────────────────────────────────────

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

# Disks backing the running system / installer media (must never be wiped)
live_media_disks() {
  local mp src
  for mp in / /iso /run/rootfsbase /nix/.ro-store /nix/store; do
    src="$(findmnt -no SOURCE "$mp" 2>/dev/null | head -n1)" || continue
    src="${src%%\[*}"   # strip btrfs subvolume suffix, e.g. /dev/sda2[/root]
    [[ "$src" == /dev/* ]] || continue
    lsblk -nrpso NAME,TYPE "$src" 2>/dev/null | awk '$2 == "disk" {print $1}' || true
  done | sort -u
}

# Prints: NAME<TAB>SIZE<TAB>TRAN<TAB>MODEL for every installable disk
list_candidate_disks() {
  lsblk -J -d -p -o NAME,TYPE,SIZE,MODEL,TRAN,RO 2>/dev/null \
    | jq -r '
        .blockdevices[]
        | select(.type == "disk")
        | select(.ro != true and .ro != "1")
        | select(.name | test("^/dev/(loop|zram|ram|sr|fd)|boot[0-9]+$|rpmb$") | not)
        | [.name, (.size // "?"), (.tran // "-"), ((.model // "") | gsub("^\\s+|\\s+$"; "") | if . == "" then "-" else . end)]
        | @tsv'
}

disk_contents_summary() {
  local fstypes
  fstypes=$(lsblk -nrpo FSTYPE "$1" 2>/dev/null | awk 'NF' | sort -u | paste -sd, - || true)
  echo "${fstypes:-empty}"
}

select_disk() {
  DISK_FULL="$1"
  DISK="$(basename "$DISK_FULL")"
  DISK_BY_ID="$(resolve_disk_by_id "$DISK_FULL")"
}

pick_disk() {
  step_header "SPEICHERMEDIUM // Target Disk"

  if [[ "$DISKO_MODE" == "none" ]]; then
    warn "No disko.nix found for '$HOST' — skipping disk selection."
    return
  fi

  [[ "$DISKO_MODE" != "generated" ]] \
    && info "Current device in hosts/$HOST/disko.nix: $DISKO_CURRENT"

  local live_disks=()
  mapfile -t live_disks < <(live_media_disks)

  if [[ -n "$ARG_DISK" ]]; then
    local real
    real="$(readlink -f "$ARG_DISK" 2>/dev/null || true)"
    [[ -b "$real" ]] || die "--disk '$ARG_DISK' is not a block device."
    [[ "$(lsblk -dno TYPE "$real" 2>/dev/null)" == "disk" ]] \
      || die "--disk '$ARG_DISK' is not a whole disk (partition given?)."
    in_array "$real" "${live_disks[@]}" \
      && die "--disk '$ARG_DISK' holds the running system / installer media."
    select_disk "$real"
  else
    info "Scanning available disks..."
    for d in "${live_disks[@]}"; do
      muted "Hiding $d (running system / installer media)"
    done
    echo ""

    local entries=() name size tran model
    while IFS=$'\t' read -r name size tran model; do
      [[ -n "$name" ]] || continue
      in_array "$name" "${live_disks[@]}" && continue
      entries+=("$(printf '%-16s %8s  %-5s %-28.28s [%s]' \
        "$name" "$size" "$tran" "$model" "$(disk_contents_summary "$name")")")
    done < <(list_candidate_disks)

    if [[ ${#entries[@]} -eq 0 ]]; then
      die "No installable disks found (installer media is excluded)."
    fi

    local selected
    selected=$(printf '%s\n' "${entries[@]}" \
      | gum choose \
          --header "Select target disk for '$HOST':" \
          --cursor.foreground "$C_PRIMARY" \
          --selected.foreground "$C_ACCENT") || die "No disk selected. Aborting."
    select_disk "$(awk '{print $1}' <<< "$selected")"
  fi

  ok "Selected disk: $DISK_FULL"
  if [[ "$DISK_BY_ID" == /dev/disk/by-id/* ]]; then
    ok "Resolved by-id: $DISK_BY_ID"
  else
    warn "No /dev/disk/by-id symlink found for $DISK_FULL — falling back to $DISK_BY_ID"
  fi

  # Multi-disk layouts: only the first disk device is rewritten
  if [[ "$DISKO_MODE" == "hardcoded" && "$DISKO_DISK_COUNT" -gt 1 ]]; then
    warn "hosts/$HOST/disko.nix defines $DISKO_DISK_COUNT disks — only the first ($DISKO_CURRENT) will be changed."
    local other
    while IFS= read -r other; do
      [[ -z "$other" || "$other" == "$DISKO_CURRENT" ]] && continue
      if [[ -e "$other" ]]; then
        muted "Other disk (unchanged, will ALSO be wiped): $other"
      else
        warn "Other disk not present on this machine: $other"
      fi
    done < <(grep -oE 'device[[:space:]]*=[[:space:]]*"/dev/[^"]+"' "$DISKO_FILE" | sed -E 's/.*"([^"]+)"/\1/')
  fi

  echo ""
  local warn_suffix=""
  $DRY_RUN && warn_suffix=$'\n'"(Dry-run mode: no files or disks will be modified)"

  gum style \
    --border double \
    --border-foreground "$C_ERR" \
    --foreground "$C_ERR" \
    --bold \
    --padding "0 2" \
    --margin "0 2" \
    "▲ WARNUNG // DESTRUKTIVER EINGRIFF" \
    "Target:   ${DISK_BY_ID}" \
    "Contents: $(disk_contents_summary "$DISK_FULL")" \
    "All data on ${DISK_FULL} will be permanently erased!${warn_suffix}"
  echo ""

  if $ASSUME_YES; then
    warn "Disk erase auto-confirmed (--yes)."
  elif $DRY_RUN; then
    gum confirm --default=false --prompt.foreground "$C_WARN" \
      "Use $DISK_FULL as the target disk?" || die "Aborted by user."
  else
    local typed
    typed=$(gum input \
      --header "Type '$DISK' to confirm erasing $DISK_FULL:" \
      --placeholder "$DISK") || die "Aborted by user."
    [[ "$typed" == "$DISK" ]] || die "Confirmation '$typed' did not match '$DISK' — aborting."
    ok "Erase confirmed for $DISK_FULL"
  fi
}

# ── Installation Summary ──────────────────────────────────────

# kv_card <label> <value> [<label> <value>...]
kv_card() {
  local out=""
  while [[ $# -ge 2 ]]; do
    out+="$(printf '%-13s %s' "$1" "$2")"$'\n'
    shift 2
  done
  printf '%s' "${out%$'\n'}"
}

show_summary() {
  step_header "ÜBERSICHT // Installation Summary"

  local mode_label="LIVE INSTALL"
  $DRY_RUN && mode_label="DRY-RUN (no changes)"

  local disko_label="skipped (no disko.nix)"
  [[ "$DISKO_MODE" != "none" ]] && disko_label="hosts/$HOST/disko.nix"

  local prebuild_label="ask"
  [[ "$PREBUILD" == "yes" ]] && prebuild_label="yes"

  local card
  if $IS_NEW_HOST; then
    local desktop_label="none (headless server)"
    if [[ "$NEW_HOST_DESKTOP_TYPE" == "de" ]]; then
      desktop_label="$NEW_HOST_DESKTOP (DE)"
    elif [[ "$NEW_HOST_DESKTOP_TYPE" == "wm" ]]; then
      desktop_label="$NEW_HOST_DESKTOP (WM, shell: $NEW_HOST_WM_SHELL)"
    fi
    local enc_label="none"
    $NEW_HOST_LUKS && enc_label="LUKS2 (cryptroot)"
    local swap_label="none"
    [[ "$NEW_HOST_SWAP_GB" -gt 0 ]] && swap_label="${NEW_HOST_SWAP_GB} GiB swapfile"

    card="$(kv_card \
      "Mode:"       "$mode_label" \
      "Host:"       "$HOST (NEW)" \
      "System:"     "$NEW_HOST_SYSTEM" \
      "Users:"      "${HOST_USERS[*]}" \
      "Theme:"      "$NEW_HOST_THEME" \
      "Mono Font:"  "${NEW_HOST_MONO_NAME:-default}" \
      "Timezone:"   "$NEW_HOST_TIMEZONE" \
      "Locale:"     "$NEW_HOST_LOCALE" \
      "Keyboard:"   "$NEW_HOST_KB_LAYOUT" \
      "Desktop:"    "$desktop_label" \
      "Filesystem:" "$NEW_HOST_FS" \
      "Encryption:" "$enc_label" \
      "Swap:"       "$swap_label" \
      "Boot Mode:"  "$BOOT_MODE" \
      "Disk:"       "${DISK_FULL:-n/a}" \
      "Disk by-id:" "${DISK_BY_ID:-n/a}" \
      "Pre-build:"  "$prebuild_label" \
      "Flake:"      "$FLAKE_DIR#$HOST")"
  else
    card="$(kv_card \
      "Mode:"       "$mode_label" \
      "Host:"       "$HOST" \
      "Boot Mode:"  "$BOOT_MODE" \
      "Disk:"       "${DISK_FULL:-n/a}" \
      "Disk by-id:" "${DISK_BY_ID:-n/a}" \
      "Disko:"      "$disko_label" \
      "Pre-build:"  "$prebuild_label" \
      "Flake:"      "$FLAKE_DIR#$HOST")"
  fi

  gum style \
    --border double \
    --border-foreground "$C_PRIMARY" \
    --padding "1 3" \
    --margin "0 2" \
    "$card"
  log_line $'Summary:\n'"$card"

  echo ""
  if ! ask yes "Proceed with installation?" --default=false --prompt.foreground "$C_ACCENT"; then
    die "Aborted by user."
  fi
}

# ── Prepare Configuration ─────────────────────────────────────

setup_work_dir() {
  if $DRY_RUN; then
    SCRATCH_DIR="$(mktemp -d -t nixos-install-XXXXXX)"
    WORK_DIR="$SCRATCH_DIR/$(basename "$FLAKE_DIR")"
    cp -a "$FLAKE_DIR" "$WORK_DIR"
    info "Dry-run: config changes go to a scratch copy ($WORK_DIR)"
  else
    WORK_DIR="$FLAKE_DIR"
  fi
  DISKO_FILE="$WORK_DIR/hosts/$HOST/disko.nix"
}

# replace_first_device <file> <parameterized|hardcoded> <old> <new>
# Rewrites only the FIRST matching device string (literal match, no regex
# escaping issues). Returns 1 if nothing was replaced.
replace_first_device() {
  local file="$1" mode="$2" old="$3" new="$4" tmp
  tmp="$(mktemp)"
  if awk -v mode="$mode" -v old="$old" -v new="$new" '
    !done {
      if (mode == "parameterized") found = match($0, /deviceDisk[[:space:]]*\?[[:space:]]*"/)
      else                         found = match($0, /device[[:space:]]*=[[:space:]]*"/)
      if (found) {
        pre  = substr($0, 1, RSTART + RLENGTH - 1)
        rest = substr($0, RSTART + RLENGTH)
        if (substr(rest, 1, length(old) + 1) == old "\"") {
          $0 = pre new substr(rest, length(old) + 1)
          done = 1
        }
      }
    }
    { print }
    END { exit(done ? 0 : 1) }
  ' "$file" >"$tmp"; then
    cat "$tmp" >"$file"
    rm -f "$tmp"
    return 0
  fi
  rm -f "$tmp"
  return 1
}

update_disko_device() {
  if [[ "$DISKO_MODE" != "parameterized" && "$DISKO_MODE" != "hardcoded" ]] || [[ ! -f "$DISKO_FILE" ]]; then
    return 0
  fi

  if [[ "$DISKO_CURRENT" == "$DISK_BY_ID" ]]; then
    ok "hosts/$HOST/disko.nix already points to $DISK_BY_ID"
    return 0
  fi

  if replace_first_device "$DISKO_FILE" "$DISKO_MODE" "$DISKO_CURRENT" "$DISK_BY_ID"; then
    ok "Updated hosts/$HOST/disko.nix: '$DISKO_CURRENT' -> '$DISK_BY_ID'"
  else
    die "Could not find device \"$DISKO_CURRENT\" in hosts/$HOST/disko.nix to update."
  fi
}

generate_hardware_config() {
  local hw_file="$WORK_DIR/hosts/$HOST/hardware-configuration.nix"
  # Existing hosts only get one if they already use hardware-configuration.nix
  if ! $IS_NEW_HOST && [[ ! -f "$hw_file" ]]; then
    return 0
  fi

  info "Detecting hardware for '$HOST'..."
  local tmp_hw
  tmp_hw="$(mktemp)"
  # --no-filesystems: disko owns fileSystems, so the live system can be probed
  # before partitioning (lets us evaluate / pre-build the real config).
  if as_root nixos-generate-config --no-filesystems --show-hardware-config >"$tmp_hw" 2>>"$LOG_FILE"; then
    cat "$tmp_hw" >"$hw_file"
    rm -f "$tmp_hw"
    ok "Generated hosts/$HOST/hardware-configuration.nix"
  else
    rm -f "$tmp_hw"
    $DRY_RUN || die "nixos-generate-config failed (see $LOG_FILE)."
    warn "nixos-generate-config failed — keeping placeholder (dry-run)."
  fi
}

prepare_config() {
  step_header "SYNTHESE // Prepare Configuration"

  setup_work_dir

  if $IS_NEW_HOST; then
    generate_new_host_files
  else
    update_disko_device
  fi

  generate_hardware_config
}

# ── Validate Configuration (before touching the disk) ─────────

flake_attr() {
  printf '%s#nixosConfigurations."%s".%s' "$WORK_DIR" "$HOST" "$1"
}

eval_config() {
  local out
  out="$(mktemp)"
  while ! spin_capture "$out" "Evaluating nixosConfigurations.$HOST..." \
      "${NIX[@]}" eval --raw "$(flake_attr config.system.build.toplevel.drvPath)"; do
    cat "$out" >>"$LOG_FILE"
    error "Evaluation of '$HOST' failed:"
    tail -n 30 "$out" | sed 's/^/    /' >&2
    $ASSUME_YES && die "Configuration does not evaluate — nothing was changed on disk."
    info "Nothing has been written to disk yet. Fix the config in $WORK_DIR and retry."
    recovery_menu "Evaluation"
  done
  ok "Configuration evaluates: $(tail -n1 "$out")"
  rm -f "$out"
}

check_bios_bootloader() {
  [[ "$BOOT_MODE" == "BIOS" ]] || return 0

  local supported
  supported=$("${NIX[@]}" eval --json "$(flake_attr config.boot.loader)" --apply '
    l: ((l.limine.enable or false) && (l.limine.biosSupport or false))
       || ((l.grub.enable or false) && (l.grub.devices or [ ]) != [ ] && (l.grub.devices or [ ]) != [ "nodev" ])
  ' 2>>"$LOG_FILE" || echo "unknown")

  case "$supported" in
    true) ok "Bootloader supports legacy BIOS" ;;
    *)
      warn "This machine boots in legacy BIOS mode, but '$HOST' has no BIOS-capable bootloader"
      warn "(needs boot.loader.limine.biosSupport + biosDevice, or GRUB with a device)."
      if ! ask no "The installed system will probably NOT boot. Continue anyway?" --default=false; then
        die "Aborted — enable BIOS support in the host config or boot the installer in UEFI mode."
      fi
      ;;
  esac
}

maybe_prebuild() {
  local want=false
  if [[ "$PREBUILD" == "yes" ]]; then
    want=true
  elif ! $ASSUME_YES; then
    local mem_kb
    mem_kb=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)
    if gum confirm --default=false \
      "Pre-build the full system before partitioning? (catches build errors early; live ISOs build into RAM — $((mem_kb / 1024 / 1024)) GiB available)"; then
      want=true
    fi
  fi
  $want || return 0

  info "Building system closure for '$HOST' (this can take a while)..."
  while ! log_exec "${NIX[@]}" build --no-link -L "$(flake_attr config.system.build.toplevel)"; do
    error "Build failed — nothing was written to disk. Full log: $LOG_FILE"
    $ASSUME_YES && die "Build failed (non-interactive mode)."
    recovery_menu "Build"
  done
  SYSTEM_TOPLEVEL=$("${NIX[@]}" eval --raw "$(flake_attr config.system.build.toplevel.outPath)")
  ok "System built: $SYSTEM_TOPLEVEL"
}

validate_config() {
  step_header "KALIBRIERUNG // Validate Configuration"
  eval_config
  check_bios_bootloader
  maybe_prebuild
}

# ── Release Target Disk (busy mounts / swap) ──────────────────

release_target_disk() {
  [[ "$DISKO_MODE" == "none" ]] && return 0
  step_header "FREIGABE // Release Target Disk"

  local disk_devs=()
  mapfile -t disk_devs < <(lsblk -nrpo NAME "$DISK_FULL" 2>/dev/null || true)

  local critical=(/ /iso /nix /nix/store /nix/.ro-store /run/rootfsbase /boot)
  local mounts=() target source
  while read -r target source; do
    source="${source%%\[*}"
    target="$(printf '%b' "${target//\\x/\\x}")"   # decode \x20 escapes
    if in_array "$source" "${disk_devs[@]}"; then
      in_array "$target" "${critical[@]}" \
        && die "$DISK_FULL is mounted at $target by the running system — refusing to continue."
      mounts+=("$target")
    elif [[ "$target" == /mnt || "$target" == /mnt/* ]]; then
      mounts+=("$target")
    fi
  done < <(findmnt -rno TARGET,SOURCE 2>/dev/null || true)

  local swaps=() sw
  while read -r sw; do
    [[ -z "$sw" ]] && continue
    if in_array "$sw" "${disk_devs[@]}" || [[ "$sw" == /mnt/* ]]; then
      swaps+=("$sw")
    fi
  done < <(swapon --noheadings --raw --show=NAME 2>/dev/null || true)

  if [[ ${#mounts[@]} -eq 0 && ${#swaps[@]} -eq 0 ]]; then
    ok "$DISK_FULL and /mnt are not in use"
    return 0
  fi

  warn "The following are in use and must be released before partitioning:"
  for target in "${mounts[@]}"; do muted "mount: $target"; done
  for sw in "${swaps[@]}"; do muted "swap:  $sw"; done

  if ! ask yes "Unmount / swapoff these now?" --default=true; then
    die "Aborted — release the disk manually and re-run."
  fi

  for sw in "${swaps[@]}"; do
    run_cmd as_root swapoff "$sw"
  done
  if mountpoint -q /mnt 2>/dev/null; then
    run_cmd as_root umount -R /mnt
  fi
  # Deepest mount points first
  local m
  while IFS= read -r m; do
    [[ -z "$m" ]] && continue
    findmnt -rno TARGET "$m" &>/dev/null || continue   # already gone
    run_cmd as_root umount "$m"
  done < <(printf '%s\n' "${mounts[@]}" | awk '{print length, $0}' | sort -rn | cut -d' ' -f2-)

  ok "Target disk released"
}

# ── Disko Partitioning ────────────────────────────────────────

run_disko() {
  step_header "PARTITIONIERUNG // Format Disk (Disko)"

  if [[ "$DISKO_MODE" == "none" ]]; then
    warn "No disko.nix for '$HOST' — skipping partitioning."
    return
  fi

  # LUKS passphrase is handed to disko through a short-lived root-only file
  if $IS_NEW_HOST && $NEW_HOST_LUKS && ! $DRY_RUN; then
    (umask 077 && printf '%s' "$NEW_HOST_LUKS_PASS" >"$LUKS_KEY_FILE")
  fi

  info "Running disko on $DISK_BY_ID..."
  echo ""

  # Use the disko version pinned in flake.lock (matches the NixOS module)
  local disko_cmd=(
    as_root "${NIX[@]}" run --inputs-from "$WORK_DIR" disko --
    --mode "destroy,format,mount"
    --yes-wipe-all-disks
  )
  if [[ "$DISKO_MODE" == "parameterized" ]]; then
    disko_cmd+=(--argstr deviceDisk "$DISK_BY_ID")
  fi
  disko_cmd+=("$DISKO_FILE")

  run_with_recovery "Disko" "${disko_cmd[@]}"

  if [[ -f "$LUKS_KEY_FILE" ]]; then
    shred -u "$LUKS_KEY_FILE" 2>/dev/null || rm -f "$LUKS_KEY_FILE"
  fi
  NEW_HOST_LUKS_PASS=""

  if $DRY_RUN; then
    ok "Disko step simulated."
    return
  fi

  mountpoint -q /mnt || die "Disko finished, but /mnt is not mounted. Please check the output above."
  ok "Disk partitioned and mounted at /mnt"
  if grep -qE 'mountpoint[[:space:]]*=[[:space:]]*"/boot"' "$DISKO_FILE" && ! mountpoint -q /mnt/boot; then
    die "/mnt/boot is not mounted although disko.nix defines it."
  fi
}

# ── NixOS Installation ────────────────────────────────────────

run_install() {
  step_header "EINSATZ // Install NixOS"

  local install_cmd=(as_root nixos-install --no-root-passwd --show-trace)
  if [[ -n "$SYSTEM_TOPLEVEL" ]]; then
    info "Installing pre-built system: $SYSTEM_TOPLEVEL"
    install_cmd+=(--system "$SYSTEM_TOPLEVEL")
  else
    info "Running nixos-install for flake: $WORK_DIR#$HOST"
    install_cmd+=(--flake "$WORK_DIR#$HOST")
  fi
  echo ""

  run_with_recovery "nixos-install" "${install_cmd[@]}"

  ok "NixOS installation complete."
}

# ── Copy Config Repo to Configured Users ──────────────────────

resolve_host_users() {
  if $IS_NEW_HOST && [[ ${#HOST_USERS[@]} -gt 0 ]]; then
    return
  fi

  HOST_USERS=()

  local eval_users=""
  eval_users=$("${NIX[@]}" eval --json "$(flake_attr config.home-manager.users)" \
    --apply builtins.attrNames 2>/dev/null \
    | jq -r '.[]' 2>/dev/null || true)

  if [[ -n "$eval_users" ]]; then
    while IFS= read -r u; do
      [[ -n "$u" ]] && HOST_USERS+=("$u")
    done <<< "$eval_users"
    return
  fi

  # Fallback: scan users/*/default.nix if flake eval wasn't available
  if [[ -d "$WORK_DIR/users" ]]; then
    for userdir in "$WORK_DIR/users"/*/; do
      [[ -f "$userdir/default.nix" ]] || continue
      HOST_USERS+=("$(basename "$userdir")")
    done
  fi
}

prune_repo_to_host() {
  local repo_dir="$1"

  if $DRY_RUN; then
    muted "[dry-run] Prune $repo_dir to keep only host '$HOST' and users (${HOST_USERS[*]})"
    return 0
  fi

  # Remove other host directories
  for dir in "$repo_dir"/hosts/*/; do
    [[ -d "$dir" ]] || continue
    local h
    h="$(basename "$dir")"
    if [[ "$h" != "$HOST" ]]; then
      as_root rm -rf "$dir"
    fi
  done

  # Remove other user directories
  for dir in "$repo_dir"/users/*/; do
    [[ -d "$dir" ]] || continue
    local u
    u="$(basename "$dir")"
    if ! in_array "$u" "${HOST_USERS[@]}"; then
      as_root rm -rf "$dir"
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
    ' "$flake_file" >"$tmp_flake"
    as_root cp "$tmp_flake" "$flake_file"
    rm -f "$tmp_flake"
  fi
}

copy_config_to_users() {
  step_header "ARCHIV // Copy Config to Users"

  info "Resolving configured users for '$HOST'..."
  resolve_host_users

  if [[ ${#HOST_USERS[@]} -eq 0 ]]; then
    warn "No configured users found for '$HOST' — skipping config copy."
    return
  fi

  ok "Configured users: ${HOST_USERS[*]}"

  local prune_others=false
  echo ""
  if ask no "Remove other hosts & users from the copied config (keep only '$HOST' and '${HOST_USERS[*]}')?" --default=false; then
    prune_others=true
  fi

  for user in "${HOST_USERS[@]}"; do
    local target_repo_dir="/mnt/home/$user/.config/nixos-config"

    info "Copying repo to /home/$user/.config/nixos-config..."
    run_cmd as_root mkdir -p "$target_repo_dir"
    run_cmd as_root cp -a "$WORK_DIR/." "$target_repo_dir/"

    if $prune_others; then
      prune_repo_to_host "$target_repo_dir"
      ok "Pruned other hosts & users from /home/$user/.config/nixos-config"
    fi

    run_cmd as_root nixos-enter --root /mnt -- \
      bash -c "chown -R '$user':\$(id -gn '$user') '/home/$user/.config'"

    ok "Copied config for '$user' -> /home/$user/.config/nixos-config"
  done
}

# ── Set Passwords ─────────────────────────────────────────────

set_user_password() {
  local target_user="$1"

  if $DRY_RUN; then
    muted "[dry-run] $(print_cmd as_root nixos-enter --root /mnt -- passwd "$target_user")"
    return
  fi

  info "Setting password for '$target_user'..."
  while ! as_root nixos-enter --root /mnt -- passwd "$target_user"; do
    warn "Password update failed for '$target_user'."
    if ! gum confirm "Retry setting password for '$target_user'?"; then
      warn "Skipped password for '$target_user'."
      return
    fi
  done
  ok "Password set for '$target_user'."
}

set_passwords() {
  step_header "ZUGANG // Set Passwords"

  if $SKIP_PASSWORDS; then
    warn "Skipping passwords (--no-passwords). Users without a declarative password cannot log in yet."
    return
  fi
  if $ASSUME_YES && ! [[ -t 0 ]]; then
    warn "No terminal for password prompts — skipping. Set them later with 'nixos-enter --root /mnt -- passwd <user>'."
    return
  fi

  if ask no "Set a password for 'root'?" --default=false; then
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

# ── Finish & Reboot ───────────────────────────────────────────

finish_and_reboot() {
  CURRENT_STEP="finish"
  echo ""
  local summary_lines
  summary_lines="$(kv_card \
    "Host:" "$HOST" \
    "Disk:" "${DISK_BY_ID:-n/a}" \
    "Users:" "${HOST_USERS[*]:-none}" \
    "Log:" "$($DRY_RUN && echo "$LOG_FILE" || echo "/var/log/nixos-install.log")")"

  local title="● PROVISIONIERUNG ABGESCHLOSSEN // INSTALL COMPLETE"
  $DRY_RUN && title="◈ TESTLAUF ABGESCHLOSSEN // DRY-RUN COMPLETE (NO CHANGES)"

  log_line "$title"
  save_log_to_target

  gum style \
    --border double \
    --border-foreground "$C_OK" \
    --padding "1 4" \
    --margin "1 0" \
    "$(gum style --foreground "$C_OK" --bold "$title")" \
    "" \
    "$summary_lines" \
    "" \
    "$(gum style --foreground "$C_MUTED" "AEON // REMEMBER OUR PROMISE")"

  echo ""
  if $AUTO_REBOOT; then
    info "Rebooting (--reboot)..."
    run_cmd as_root reboot
  elif $ASSUME_YES; then
    info "Reboot skipped (use --reboot to reboot automatically)."
  elif gum confirm --default=false --prompt.foreground "$C_ACCENT" "Reboot now?"; then
    run_cmd as_root reboot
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
  prepare_config        # generate / patch files (scratch copy in dry-run)
  validate_config       # eval (+ optional build) BEFORE wiping anything
  release_target_disk
  run_disko
  run_install
  copy_config_to_users
  set_passwords
  finish_and_reboot
}

main
