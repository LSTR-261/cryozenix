#!/usr/bin/env bash
# ──────────────────────────────────────────────────────────────
# AEON // NEUEINHEIT-ASSISTENT — New Host & User Wizard
# (sourced by install.sh)
# ──────────────────────────────────────────────────────────────

IS_NEW_HOST=false
NEW_HOST_SYSTEM="x86_64-linux"
NEW_HOST_THEME="rose-pine"
NEW_HOST_TIMEZONE="Europe/Berlin"
NEW_HOST_LOCALE="en_US.UTF-8"
NEW_HOST_KB_LAYOUT="us"
NEW_HOST_MONO_PKG=""
NEW_HOST_MONO_NAME=""
NEW_HOST_FS="ext4"               # ext4 | btrfs
NEW_HOST_LUKS=false
NEW_HOST_LUKS_PASS=""
NEW_HOST_SWAP_GB=0
NEW_HOST_DESKTOP_TYPE="none"     # none | de | wm
NEW_HOST_DESKTOP=""              # gnome | plasma6 | xfce | cosmic | niri | hyprland | sway | i3
NEW_HOST_WM_SHELL="none"         # noctalia | waybar | polybar | none
NEW_HOST_NIXOS_MODS=()
NEW_HOST_HM_MODS=()
NEW_HOST_SYS_PKGS=""
NEW_HOST_HM_PKGS=""

# New users created during the wizard:
# Parallel arrays for simplicity & bash 4+ compatibility
NEW_USER_NAMES=()
NEW_USER_SHELLS=()
NEW_USER_PKGS=()

# ── Helper: safe multi-line template rendering ────────────────

render_template() {
  local template_file="$1"
  shift
  local content
  content="$(<"$template_file")"

  shopt -u patsub_replacement 2>/dev/null || true
  while [[ $# -ge 2 ]]; do
    local key="$1"
    local val="$2"
    shift 2
    content="${content//\{\{${key}\}\}/$val}"
  done
  printf '%s\n' "$content"
}

format_pkg_list() {
  local raw="$1"
  local out=""
  for pkg in $raw; do
    out+="    ${pkg}"$'\n'
  done
  printf '%s' "$out"
}

# ── Wizard Sub-steps ──────────────────────────────────────────

wizard_hostname() {
  while true; do
    HOST=$(gum input \
      --header "Enter a hostname for the new machine:" \
      --placeholder "e.g. workstation, homelab, laptop") || die "Aborted."

    HOST="${HOST,,}" # lowercase
    if [[ ! "$HOST" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
      warn "Hostname must use lowercase letters, numbers, and hyphens only."
      continue
    fi
    if [[ -d "$FLAKE_DIR/hosts/$HOST" ]]; then
      warn "Host '$HOST' already exists in hosts/. Choose another name."
      continue
    fi
    break
  done
  ok "Hostname: $HOST"
}

wizard_create_user() {
  local uname ushell upkgs

  while true; do
    uname=$(gum input \
      --header "New username:" \
      --placeholder "e.g. alice") || die "Aborted."
    uname="${uname,,}"

    if [[ ! "$uname" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
      warn "Invalid Linux username. Use lowercase letters, digits, '_' or '-'."
      continue
    fi
    if [[ -d "$FLAKE_DIR/users/$uname" ]]; then
      warn "User '$uname' already exists in users/."
      continue
    fi
    if in_array "$uname" "${NEW_USER_NAMES[@]}"; then
      warn "User '$uname' was already added."
      continue
    fi
    break
  done

  ushell=$(gum choose \
    --header "Select login shell for '$uname':" \
    --cursor.foreground "$C_PRIMARY" \
    "fish" "zsh" "bash" "nushell") || die "Aborted."

  upkgs=$(gum input \
    --header "Extra Home Manager packages for '$uname' (optional, space-separated):" \
    --placeholder "e.g. tree jq htop") || upkgs=""

  NEW_USER_NAMES+=("$uname")
  NEW_USER_SHELLS+=("$ushell")
  NEW_USER_PKGS+=("$upkgs")
  HOST_USERS+=("$uname")
  ok "Queued new user: $uname (shell: $ushell)"
}

wizard_users() {
  HOST_USERS=()
  NEW_USER_NAMES=()
  NEW_USER_SHELLS=()
  NEW_USER_PKGS=()

  local existing_users=()
  if [[ -d "$FLAKE_DIR/users" ]]; then
    for udir in "$FLAKE_DIR/users"/*/; do
      [[ -f "$udir/default.nix" ]] || continue
      existing_users+=("$(basename "$udir")")
    done
  fi

  if [[ ${#existing_users[@]} -gt 0 ]]; then
    local choices=("${existing_users[@]}" "+ Create new user")
    local picked
    picked=$(printf '%s\n' "${choices[@]}" \
      | gum choose --no-limit \
          --header "Select user(s) for '$HOST' (Space to select, Enter to confirm):" \
          --cursor.foreground "$C_PRIMARY" \
          --selected.foreground "$C_ACCENT") || die "No users selected. Aborting."

    local want_new=false
    while IFS= read -r item; do
      [[ -z "$item" ]] && continue
      if [[ "$item" == "+ Create new user" ]]; then
        want_new=true
      else
        HOST_USERS+=("$item")
      fi
    done <<< "$picked"

    if $want_new; then
      wizard_create_user
      while gum confirm --default=false "Add another new user?"; do
        wizard_create_user
      done
    fi
  else
    info "No existing users found — creating a new user."
    wizard_create_user
    while gum confirm --default=false "Add another new user?"; do
      wizard_create_user
    done
  fi

  if [[ ${#HOST_USERS[@]} -eq 0 ]]; then
    die "At least one user is required."
  fi

  ok "Users for '$HOST': ${HOST_USERS[*]}"
}

wizard_theme() {
  local themes=(
    "rose-pine"
    "vesper"
    "catppuccin-mocha"
    "catppuccin-latte"
    "gruvbox-dark-medium"
    "tokyo-night-dark"
    "nord"
    "dracula"
    "everforest"
    "kanagawa"
    "onedark"
    "solarized-dark"
    "black-metal-bathory"
    "Custom (type scheme name)"
  )

  local choice
  choice=$(printf '%s\n' "${themes[@]}" \
    | gum filter \
        --header "Select a cryostylix base16 colorscheme (type to filter):" \
        --placeholder "Search themes...") || die "Aborted."

  if [[ "$choice" == "Custom (type scheme name)" ]]; then
    NEW_HOST_THEME=$(gum input \
      --header "Enter base16-schemes theme name:" \
      --placeholder "e.g. ayu-dark") || die "Aborted."
  else
    NEW_HOST_THEME="$choice"
  fi
  ok "Colorscheme: $NEW_HOST_THEME"
}

wizard_locale_and_input() {
  # 1. Timezone
  local tz_list=""
  if command -v timedatectl &>/dev/null; then
    tz_list=$(timedatectl list-timezones 2>/dev/null || true)
  fi
  if [[ -z "$tz_list" ]]; then
    tz_list=$(printf '%s\n' \
      "Europe/Berlin" "Europe/London" "Europe/Zurich" "Europe/Paris" \
      "Europe/Vienna" "Europe/Amsterdam" "Europe/Stockholm" \
      "America/New_York" "America/Chicago" "America/Denver" "America/Los_Angeles" \
      "Asia/Tokyo" "Asia/Singapore" "Australia/Sydney" "UTC")
  fi

  NEW_HOST_TIMEZONE=$(printf '%s\n' "$tz_list" \
    | gum filter \
        --header "Select timezone (type to filter):" \
        --placeholder "e.g. Europe/Berlin") || die "Aborted."
  ok "Timezone: $NEW_HOST_TIMEZONE"

  # 2. Locale
  local locales=(
    "en_US.UTF-8"
    "en_GB.UTF-8"
    "de_DE.UTF-8"
    "de_AT.UTF-8"
    "de_CH.UTF-8"
    "fr_FR.UTF-8"
    "es_ES.UTF-8"
    "it_IT.UTF-8"
    "nl_NL.UTF-8"
    "sv_SE.UTF-8"
    "pl_PL.UTF-8"
    "ja_JP.UTF-8"
    "Custom (type locale)"
  )
  local loc_choice
  loc_choice=$(printf '%s\n' "${locales[@]}" \
    | gum filter \
        --header "Select default locale (type to filter):" \
        --placeholder "e.g. en_US.UTF-8") || die "Aborted."

  if [[ "$loc_choice" == "Custom (type locale)" ]]; then
    NEW_HOST_LOCALE=$(gum input \
      --header "Enter default locale:" \
      --placeholder "e.g. en_US.UTF-8") || die "Aborted."
  else
    NEW_HOST_LOCALE="$loc_choice"
  fi
  ok "Locale: $NEW_HOST_LOCALE"

  # 3. Keyboard layout
  local layouts=(
    "us      — US English"
    "eu      — EurKEY (US + European umlauts)"
    "de      — German"
    "gb      — UK English"
    "fr      — French"
    "es      — Spanish"
    "it      — Italian"
    "ch      — Swiss"
    "se      — Swedish"
    "dk      — Danish"
    "no      — Norwegian"
    "pl      — Polish"
    "custom  — Enter another XKB layout"
  )
  local kb_choice
  kb_choice=$(printf '%s\n' "${layouts[@]}" \
    | gum filter \
        --header "Select keyboard layout (XKB + TTY console):" \
        --placeholder "e.g. us, de, eu") || die "Aborted."

  local kb_code
  kb_code="$(awk '{print $1}' <<< "$kb_choice")"
  if [[ "$kb_code" == "custom" ]]; then
    NEW_HOST_KB_LAYOUT=$(gum input \
      --header "Enter XKB keyboard layout code:" \
      --placeholder "e.g. de, us, colemak") || die "Aborted."
  else
    NEW_HOST_KB_LAYOUT="$kb_code"
  fi
  ok "Keyboard layout: $NEW_HOST_KB_LAYOUT"

  # 4. Monospace font
  local fonts=(
    "Maple Mono NF"
    "JetBrainsMono Nerd Font"
    "FiraCode Nerd Font"
    "Iosevka Nerd Font"
    "Hack Nerd Font"
    "CaskaydiaCove Nerd Font"
    "Default (keep cryostylix default)"
  )
  local font_choice
  font_choice=$(printf '%s\n' "${fonts[@]}" \
    | gum choose \
        --header "Select monospace font (cryostylix):" \
        --cursor.foreground "$C_PRIMARY" \
        --selected.foreground "$C_ACCENT") || die "Aborted."

  case "$font_choice" in
    "Maple Mono NF")
      NEW_HOST_MONO_PKG="maple-mono.NF"
      NEW_HOST_MONO_NAME="Maple Mono NF"
      ;;
    "JetBrainsMono Nerd Font")
      NEW_HOST_MONO_PKG="nerd-fonts.jetbrains-mono"
      NEW_HOST_MONO_NAME="JetBrainsMono Nerd Font"
      ;;
    "FiraCode Nerd Font")
      NEW_HOST_MONO_PKG="nerd-fonts.fira-code"
      NEW_HOST_MONO_NAME="FiraCode Nerd Font"
      ;;
    "Iosevka Nerd Font")
      NEW_HOST_MONO_PKG="nerd-fonts.iosevka"
      NEW_HOST_MONO_NAME="Iosevka Nerd Font"
      ;;
    "Hack Nerd Font")
      NEW_HOST_MONO_PKG="nerd-fonts.hack"
      NEW_HOST_MONO_NAME="Hack Nerd Font"
      ;;
    "CaskaydiaCove Nerd Font")
      NEW_HOST_MONO_PKG="nerd-fonts.caskaydia-cove"
      NEW_HOST_MONO_NAME="CaskaydiaCove Nerd Font"
      ;;
    *)
      NEW_HOST_MONO_PKG=""
      NEW_HOST_MONO_NAME=""
      ;;
  esac
  ok "Monospace font: ${NEW_HOST_MONO_NAME:-default}"
}

wizard_desktop() {
  local kind
  kind=$(gum choose \
    --header "Select machine role / graphical environment:" \
    --cursor.foreground "$C_PRIMARY" \
    "None (headless server)" \
    "Desktop Environment (GNOME, Plasma, XFCE, COSMIC)" \
    "Window Manager (Niri, Hyprland, Sway, i3)") || die "Aborted."

  case "$kind" in
    "None"*)
      NEW_HOST_DESKTOP_TYPE="none"
      NEW_HOST_DESKTOP="none"
      NEW_HOST_WM_SHELL="none"
      ok "Graphical environment: None (headless server)"
      ;;
    "Desktop Environment"*)
      NEW_HOST_DESKTOP_TYPE="de"
      NEW_HOST_WM_SHELL="none"
      local de
      de=$(gum choose \
        --header "Choose a Desktop Environment:" \
        --cursor.foreground "$C_PRIMARY" \
        "GNOME" "KDE Plasma 6" "XFCE" "COSMIC") || die "Aborted."
      case "$de" in
        "GNOME")        NEW_HOST_DESKTOP="gnome" ;;
        "KDE Plasma 6") NEW_HOST_DESKTOP="plasma6" ;;
        "XFCE")         NEW_HOST_DESKTOP="xfce" ;;
        "COSMIC")       NEW_HOST_DESKTOP="cosmic" ;;
      esac
      ok "Desktop Environment: $de"
      ;;
    "Window Manager"*)
      NEW_HOST_DESKTOP_TYPE="wm"
      local wm
      wm=$(gum choose \
        --header "Choose a Window Manager:" \
        --cursor.foreground "$C_PRIMARY" \
        "Niri (Wayland)" \
        "Hyprland (Wayland)" \
        "Sway (Wayland)" \
        "i3 (X11)") || die "Aborted."

      case "$wm" in
        "Niri"*)     NEW_HOST_DESKTOP="niri" ;;
        "Hyprland"*) NEW_HOST_DESKTOP="hyprland" ;;
        "Sway"*)     NEW_HOST_DESKTOP="sway" ;;
        "i3"*)       NEW_HOST_DESKTOP="i3" ;;
      esac

      if [[ "$NEW_HOST_DESKTOP" == "i3" ]]; then
        local sh_pick
        sh_pick=$(gum choose \
          --header "Choose a bar/launcher for i3:" \
          --cursor.foreground "$C_PRIMARY" \
          "Polybar + Rofi" \
          "None (minimal)") || die "Aborted."
        [[ "$sh_pick" == "Polybar"* ]] && NEW_HOST_WM_SHELL="polybar" || NEW_HOST_WM_SHELL="none"
      else
        local sh_pick
        sh_pick=$(gum choose \
          --header "Choose a desktop shell / bar for $NEW_HOST_DESKTOP:" \
          --cursor.foreground "$C_PRIMARY" \
          "Noctalia (greeter + shell)" \
          "Waybar + Fuzzel" \
          "None (minimal)") || die "Aborted."
        case "$sh_pick" in
          "Noctalia"*) NEW_HOST_WM_SHELL="noctalia" ;;
          "Waybar"*)   NEW_HOST_WM_SHELL="waybar" ;;
          *)           NEW_HOST_WM_SHELL="none" ;;
        esac
      fi
      ok "Window Manager: $NEW_HOST_DESKTOP (shell: $NEW_HOST_WM_SHELL)"
      ;;
  esac
}

wizard_filesystem() {
  local fs_choice
  fs_choice=$(gum choose \
    --header "Select root filesystem layout (Disko):" \
    --cursor.foreground "$C_PRIMARY" \
    "ext4  — simple GPT + ext4 root" \
    "btrfs — subvolumes (/root, /home, /nix, snapshots) + snapper") || die "Aborted."

  if [[ "$fs_choice" == btrfs* ]]; then
    NEW_HOST_FS="btrfs"
  else
    NEW_HOST_FS="ext4"
  fi
  ok "Filesystem: $NEW_HOST_FS"

  # Full-disk encryption (LUKS2)
  NEW_HOST_LUKS=false
  NEW_HOST_LUKS_PASS=""
  if gum confirm --default=false "Enable full-disk encryption (LUKS2)?"; then
    NEW_HOST_LUKS=true
    while true; do
      local pass1 pass2
      pass1=$(gum input --password \
        --header "Enter LUKS disk encryption passphrase:" \
        --placeholder "Passphrase") || die "Aborted."
      if [[ -z "$pass1" ]]; then
        warn "Passphrase cannot be empty."
        continue
      fi
      pass2=$(gum input --password \
        --header "Confirm LUKS passphrase:" \
        --placeholder "Re-enter passphrase") || die "Aborted."
      if [[ "$pass1" != "$pass2" ]]; then
        warn "Passphrases do not match. Try again."
        continue
      fi
      # shellcheck disable=SC2034
      NEW_HOST_LUKS_PASS="$pass1"
      break
    done
    ok "Encryption: LUKS2 (cryptroot)"
  else
    ok "Encryption: none"
  fi

  # Swapfile
  NEW_HOST_SWAP_GB=0
  local swap_choice
  swap_choice=$(gum choose \
    --header "Configure a swapfile?" \
    --cursor.foreground "$C_PRIMARY" \
    "None" \
    "4 GiB" \
    "8 GiB" \
    "16 GiB" \
    "32 GiB" \
    "Custom (GiB)") || die "Aborted."

  case "$swap_choice" in
    "None")   NEW_HOST_SWAP_GB=0 ;;
    "4 GiB")  NEW_HOST_SWAP_GB=4 ;;
    "8 GiB")  NEW_HOST_SWAP_GB=8 ;;
    "16 GiB") NEW_HOST_SWAP_GB=16 ;;
    "32 GiB") NEW_HOST_SWAP_GB=32 ;;
    "Custom"*)
      while true; do
        local raw_gb
        raw_gb=$(gum input \
          --header "Enter swapfile size in GiB:" \
          --placeholder "e.g. 12") || die "Aborted."
        if [[ "$raw_gb" =~ ^[1-9][0-9]*$ ]]; then
          NEW_HOST_SWAP_GB="$raw_gb"
          break
        fi
        warn "Please enter a positive whole number."
      done
      ;;
  esac
  if [[ "$NEW_HOST_SWAP_GB" -gt 0 ]]; then
    ok "Swap: ${NEW_HOST_SWAP_GB} GiB swapfile"
  else
    ok "Swap: none"
  fi
}

wizard_modules_and_packages() {
  NEW_HOST_NIXOS_MODS=()
  NEW_HOST_HM_MODS=()

  local nixos_picked
  nixos_picked=$(gum choose --no-limit \
    --header "Select common NixOS modules (Space to toggle, Enter to continue):" \
    --cursor.foreground "$C_PRIMARY" \
    --selected.foreground "$C_ACCENT" \
    "PipeWire audio" \
    "Bluetooth" \
    "Flatpak" \
    "Podman (containers)" \
    "Libvirt / QEMU (VMs)" \
    "Steam & Gamemode" \
    "Printing (CUPS)" \
    "Firewall" || true)

  while IFS= read -r m; do
    [[ -n "$m" ]] && NEW_HOST_NIXOS_MODS+=("$m")
  done <<< "$nixos_picked"

  local hm_picked
  hm_picked=$(gum choose --no-limit \
    --header "Select common Home Manager modules (Space to toggle, Enter to continue):" \
    --cursor.foreground "$C_PRIMARY" \
    --selected.foreground "$C_ACCENT" \
    "Helix" \
    "Neovim" \
    "Starship" \
    "Direnv + nix-direnv" \
    "Yazi" \
    "Lazygit" \
    "Zoxide" \
    "Atuin" \
    "Alacritty" \
    "Firefox" || true)

  while IFS= read -r m; do
    [[ -n "$m" ]] && NEW_HOST_HM_MODS+=("$m")
  done <<< "$hm_picked"

  NEW_HOST_SYS_PKGS=$(gum input \
    --header "Extra NixOS system packages (optional, space-separated):" \
    --placeholder "e.g. btop tmux vim wget") || NEW_HOST_SYS_PKGS=""

  NEW_HOST_HM_PKGS=$(gum input \
    --header "Extra host Home Manager packages (optional, space-separated):" \
    --placeholder "e.g. ripgrep fd bat") || NEW_HOST_HM_PKGS=""

  ok "Modules & packages configured."
}

run_new_host_wizard() {
  IS_NEW_HOST=true
  # shellcheck disable=SC2034
  DISKO_MODE="generated"
  DISKO_CURRENT="new ($NEW_HOST_FS)"

  if [[ "$BOOT_MODE" == "BIOS" ]]; then
    warn "Legacy BIOS boot detected — the new host will configure Limine for BIOS boot."
  fi

  wizard_hostname
  wizard_users
  wizard_theme
  wizard_locale_and_input
  wizard_desktop
  wizard_filesystem
  wizard_modules_and_packages

  # shellcheck disable=SC2034
  DISKO_FILE="$FLAKE_DIR/hosts/$HOST/disko.nix"
  # shellcheck disable=SC2034
  DISKO_CURRENT="new ($NEW_HOST_FS$($NEW_HOST_LUKS && echo " + LUKS2" || true))"
}

# ── Snippet Builders & File Generation ────────────────────────

build_boot_snippet() {
  [[ "$BOOT_MODE" == "BIOS" ]] || return 0
  cat <<EOF
  boot.loader.limine = {
    efiSupport = false;
    biosSupport = true;
    biosDevice = "${DISK_BY_ID}";
  };

EOF
}

build_swap_snippet() {
  # Btrfs swapfile is declared directly in disko.nix as a /swap subvolume.
  if [[ "$NEW_HOST_FS" == "ext4" && "$NEW_HOST_SWAP_GB" -gt 0 ]]; then
    local swap_mb=$((NEW_HOST_SWAP_GB * 1024))
    cat <<EOF
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = ${swap_mb};
    }
  ];

EOF
  fi
}

build_btrfs_swap_subvolume() {
  [[ "$NEW_HOST_FS" == "btrfs" && "$NEW_HOST_SWAP_GB" -gt 0 ]] || return 0
  local indent="                "
  $NEW_HOST_LUKS && indent="                  "
  printf '%s"/swap" = {\n' "$indent"
  printf '%s  mountpoint = "/.swapvol";\n' "$indent"
  printf '%s  swap.swapfile.size = "%sG";\n' "$indent" "$NEW_HOST_SWAP_GB"
  printf '%s};\n' "$indent"
}

build_desktop_snippet() {
  local out=""
  case "$NEW_HOST_DESKTOP" in
    gnome)
      out+="  services.displayManager.gdm.enable = true;"$'\n'
      out+="  services.desktopManager.gnome.enable = true;"$'\n'$'\n'
      ;;
    plasma6)
      out+="  services.displayManager.sddm.enable = true;"$'\n'
      out+="  services.displayManager.sddm.wayland.enable = true;"$'\n'
      out+="  services.desktopManager.plasma6.enable = true;"$'\n'$'\n'
      ;;
    xfce)
      out+="  services.xserver.enable = true;"$'\n'
      out+="  services.xserver.desktopManager.xfce.enable = true;"$'\n'
      out+="  services.displayManager.defaultSession = \"xfce\";"$'\n'$'\n'
      ;;
    cosmic)
      out+="  services.displayManager.cosmic-greeter.enable = true;"$'\n'
      out+="  services.desktopManager.cosmic.enable = true;"$'\n'$'\n'
      ;;
    niri)
      out+="  programs.niri.enable = true;"$'\n'
      out+="  programs.xwayland.enable = true;"$'\n'
      ;;
    hyprland)
      out+="  programs.hyprland.enable = true;"$'\n'
      out+="  programs.xwayland.enable = true;"$'\n'
      ;;
    sway)
      out+="  programs.sway.enable = true;"$'\n'
      out+="  programs.xwayland.enable = true;"$'\n'
      ;;
    i3)
      out+="  services.xserver.enable = true;"$'\n'
      out+="  services.xserver.windowManager.i3.enable = true;"$'\n'
      ;;
  esac

  case "$NEW_HOST_WM_SHELL" in
    noctalia)
      out+="  services.displayManager.noctalia-greeter = {"$'\n'
      out+="    enable = true;"$'\n'
      out+="    settings.keyboard.layout = \"${NEW_HOST_KB_LAYOUT}\";"$'\n'
      out+="  };"$'\n'
      out+="  programs.noctalia.enable = true;"$'\n'$'\n'
      ;;
    waybar)
      out+="  programs.waybar.enable = true;"$'\n'$'\n'
      ;;
    polybar)
      out+=$'\n'
      ;;
    none)
      [[ -n "$out" ]] && out+=$'\n'
      ;;
  esac

  printf '%s' "$out"
}

build_nixos_modules_snippet() {
  local out=""
  for mod in "${NEW_HOST_NIXOS_MODS[@]}"; do
    case "$mod" in
      "PipeWire audio")
        out+="  services.pipewire = {"$'\n'
        out+="    enable = true;"$'\n'
        out+="    alsa.enable = true;"$'\n'
        out+="    alsa.support32Bit = true;"$'\n'
        out+="    pulse.enable = true;"$'\n'
        out+="  };"$'\n'
        out+="  security.rtkit.enable = true;"$'\n'$'\n'
        ;;
      "Bluetooth")
        out+="  hardware.bluetooth.enable = true;"$'\n'$'\n'
        ;;
      "Flatpak")
        out+="  services.flatpak.enable = true;"$'\n'$'\n'
        ;;
      "Podman (containers)")
        out+="  virtualisation.podman = {"$'\n'
        out+="    enable = true;"$'\n'
        out+="    dockerCompat = true;"$'\n'
        out+="    defaultNetwork.settings.dns_enabled = true;"$'\n'
        out+="  };"$'\n'$'\n'
        ;;
      "Libvirt / QEMU (VMs)")
        out+="  virtualisation.libvirtd.enable = true;"$'\n'
        out+="  programs.virt-manager.enable = true;"$'\n'$'\n'
        ;;
      "Steam & Gamemode")
        out+="  programs.steam.enable = true;"$'\n'
        out+="  programs.gamemode.enable = true;"$'\n'$'\n'
        ;;
      "Printing (CUPS)")
        out+="  services.printing.enable = true;"$'\n'$'\n'
        ;;
      "Firewall")
        out+="  networking.firewall.enable = true;"$'\n'$'\n'
        ;;
    esac
  done
  printf '%s' "$out"
}

build_hm_modules_snippet() {
  local out=""
  for mod in "${NEW_HOST_HM_MODS[@]}"; do
    case "$mod" in
      "Helix")               out+="  programs.helix.enable = true;"$'\n' ;;
      "Neovim")              out+="  programs.neovim.enable = true;"$'\n' ;;
      "Starship")            out+="  programs.starship.enable = true;"$'\n' ;;
      "Direnv + nix-direnv")
        out+="  programs.direnv = {"$'\n'
        out+="    enable = true;"$'\n'
        out+="    nix-direnv.enable = true;"$'\n'
        out+="  };"$'\n'
        ;;
      "Yazi")                out+="  programs.yazi.enable = true;"$'\n' ;;
      "Lazygit")             out+="  programs.lazygit.enable = true;"$'\n' ;;
      "Zoxide")              out+="  programs.zoxide.enable = true;"$'\n' ;;
      "Atuin")               out+="  programs.atuin.enable = true;"$'\n' ;;
      "Alacritty")           out+="  programs.alacritty.enable = true;"$'\n' ;;
      "Firefox")             out+="  programs.firefox.enable = true;"$'\n' ;;
    esac
  done
  [[ -n "$out" ]] && out+=$'\n'
  printf '%s' "$out"
}

register_host_in_flake() {
  local flake_file="$WORK_DIR/flake.nix"
  local users_nix=""
  for u in "${HOST_USERS[@]}"; do
    users_nix+="\"$u\" "
  done

  local headless_line=""
  [[ "$NEW_HOST_DESKTOP_TYPE" == "none" ]] && headless_line=$'\n'"        headless = true;"

  local block
  block=$(cat <<EOF
      ${HOST} = {
        users = [ ${users_nix}];
        system = "${NEW_HOST_SYSTEM}";
        theme = "${NEW_HOST_THEME}";${headless_line}
      };
EOF
)

  local tmp_flake
  tmp_flake="$(mktemp)"
  awk -v block="$block" '
    /loadHosts \{/ { in_hosts = 1 }
    in_hosts && /^    \};/ {
      print block
      in_hosts = 0
    }
    { print }
  ' "$flake_file" > "$tmp_flake"
  mv "$tmp_flake" "$flake_file"
}

generate_new_host_files() {
  $IS_NEW_HOST || return 0

  local tpl_dir="$FLAKE_DIR/templates"
  local host_dir="$WORK_DIR/hosts/$HOST"
  mkdir -p "$host_dir"

  # 1. disko.nix
  local disko_tpl="$tpl_dir/disko-${NEW_HOST_FS}.nix"
  $NEW_HOST_LUKS && disko_tpl="$tpl_dir/disko-${NEW_HOST_FS}-luks.nix"

  local swap_subvol
  swap_subvol="$(build_btrfs_swap_subvolume)"
  [[ -n "$swap_subvol" ]] && swap_subvol+=$'\n'
  render_template "$disko_tpl" \
    "DISK_DEVICE"    "$DISK_BY_ID" \
    "LUKS_KEY_FILE"  "$LUKS_KEY_FILE" \
    "SWAP_SUBVOLUME" "$swap_subvol" \
    > "$host_dir/disko.nix"

  # 2. hardware-configuration.nix (placeholder; overwritten by nixos-generate-config)
  render_template "$tpl_dir/hardware-configuration.nix" \
    "SYSTEM" "$NEW_HOST_SYSTEM" \
    > "$host_dir/hardware-configuration.nix"

  # 3. configuration.nix
  local extra_imports=""
  [[ "$NEW_HOST_FS" == "btrfs" ]] && extra_imports+="    ../../modules/nixos/btrfs.nix"$'\n'
  [[ "$NEW_HOST_DESKTOP_TYPE" != "none" ]] && extra_imports+="    ../../modules/nixos/desktop.nix"$'\n'

  local sys_pkgs="$NEW_HOST_SYS_PKGS"
  [[ "$NEW_HOST_DESKTOP" == "niri" ]] && sys_pkgs+=" xwayland-satellite"
  [[ "$NEW_HOST_WM_SHELL" == "waybar" ]] && sys_pkgs+=" fuzzel"
  [[ "$NEW_HOST_WM_SHELL" == "polybar" ]] && sys_pkgs+=" polybar rofi"

  local font_cfg=""
  if [[ -n "$NEW_HOST_MONO_PKG" ]]; then
    font_cfg+="  cryostylix.fonts.monospace = {"$'\n'
    font_cfg+="    package = pkgs.${NEW_HOST_MONO_PKG};"$'\n'
    font_cfg+="    name = \"${NEW_HOST_MONO_NAME}\";"$'\n'
    font_cfg+="  };"$'\n'$'\n'
  fi

  local boot_cfg swap_cfg desktop_cfg nixos_mods_cfg sys_pkgs_fmt
  boot_cfg="$(build_boot_snippet)"
  [[ -n "$boot_cfg" ]] && boot_cfg+=$'\n'$'\n'
  swap_cfg="$(build_swap_snippet)"
  [[ -n "$swap_cfg" ]] && swap_cfg+=$'\n'$'\n'
  desktop_cfg="$(build_desktop_snippet)"
  [[ -n "$desktop_cfg" ]] && desktop_cfg+=$'\n'$'\n'
  nixos_mods_cfg="$(build_nixos_modules_snippet)"
  [[ -n "$nixos_mods_cfg" ]] && nixos_mods_cfg+=$'\n'$'\n'
  sys_pkgs_fmt="$(format_pkg_list "$sys_pkgs")"
  [[ -n "$sys_pkgs_fmt" ]] && sys_pkgs_fmt+=$'\n'

  render_template "$tpl_dir/host-configuration.nix" \
    "EXTRA_IMPORTS"   "$extra_imports" \
    "TIMEZONE"        "$NEW_HOST_TIMEZONE" \
    "LOCALE"          "$NEW_HOST_LOCALE" \
    "KB_LAYOUT"       "$NEW_HOST_KB_LAYOUT" \
    "BOOT_CONFIG"     "$boot_cfg" \
    "SWAP_CONFIG"     "$swap_cfg" \
    "FONT_CONFIG"     "$font_cfg" \
    "DESKTOP_CONFIG"  "$desktop_cfg" \
    "NIXOS_MODULES"   "$nixos_mods_cfg" \
    "SYSTEM_PACKAGES" "$sys_pkgs_fmt" \
    > "$host_dir/configuration.nix"

  # 4. host home.nix
  local hm_mods_cfg hm_pkgs_fmt
  hm_mods_cfg="$(build_hm_modules_snippet)"
  [[ -n "$hm_mods_cfg" ]] && hm_mods_cfg+=$'\n'$'\n'
  hm_pkgs_fmt="$(format_pkg_list "$NEW_HOST_HM_PKGS")"
  [[ -n "$hm_pkgs_fmt" ]] && hm_pkgs_fmt+=$'\n'

  render_template "$tpl_dir/host-home.nix" \
    "HM_MODULES"      "$hm_mods_cfg" \
    "HOME_PACKAGES"   "$hm_pkgs_fmt" \
    > "$host_dir/home.nix"

  ok "Generated hosts/$HOST/{configuration.nix,home.nix,disko.nix,hardware-configuration.nix}"

  # 5. New users
  for i in "${!NEW_USER_NAMES[@]}"; do
    local u="${NEW_USER_NAMES[$i]}"
    local sh="${NEW_USER_SHELLS[$i]}"
    local pkgs="${NEW_USER_PKGS[$i]}"
    local udir="$WORK_DIR/users/$u"
    mkdir -p "$udir"

    local shell_enable=""
    case "$sh" in
      fish) shell_enable="  programs.fish.enable = true;"$'\n' ;;
      zsh)  shell_enable="  programs.zsh.enable = true;"$'\n' ;;
    esac

    render_template "$tpl_dir/user.nix" \
      "USERNAME"     "$u" \
      "USER_SHELL"   "$sh" \
      "SHELL_ENABLE" "$shell_enable" \
      > "$udir/default.nix"

    local user_pkgs_fmt
    user_pkgs_fmt="$(format_pkg_list "$pkgs")"
    [[ -n "$user_pkgs_fmt" ]] && user_pkgs_fmt+=$'\n'

    render_template "$tpl_dir/user-home.nix" \
      "USER_SHELL"    "$sh" \
      "USER_PACKAGES" "$user_pkgs_fmt" \
      > "$udir/home.nix"

    ok "Generated users/$u/{default.nix,home.nix}"
  done

  # 6. Register in flake.nix
  register_host_in_flake
  ok "Registered '$HOST' in flake.nix"

  # 7. Stage new files in git so Nix flakes sees them reliably
  if git -C "$WORK_DIR" rev-parse --is-inside-work-tree &>/dev/null; then
    git -C "$WORK_DIR" add "hosts/$HOST"
    for u in "${NEW_USER_NAMES[@]}"; do
      git -C "$WORK_DIR" add "users/$u"
    done
    ok "Staged new files in git (required for Nix flake evaluation)"
  fi
}
