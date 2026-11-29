#!/usr/bin/env bash
#
# qsDots installer — interactive, confirm-before-change.
# Usage:
#   ./install.sh              # full guided install
#   ./install.sh --stow-only  # skip package / service steps
#   ./install.sh --dry-run    # report only, change nothing
#

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
cd "$REPO_ROOT"

DRY_RUN=0
STOW_ONLY=0

# ---------------------------------------------------------------------------
# Package lists
# ---------------------------------------------------------------------------
OFFICIAL_PKGS=(
  hyprland hypridle hyprlock hyprsunset
  quickshell
  xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
  stow
  pipewire pipewire-pulse wireplumber
  networkmanager bluez bluez-utils upower
  imagemagick inotify-tools curl brightnessctl playerctl cava
  ttf-googlesanscode-nerd
  papirus-icon-theme
  gtk3 dconf gsettings-desktop-schemas
  qt6-wayland qt6-imageformats qt6-declarative
  kitty nautilus
)

AUR_PKGS=(
  awww
  matugen
  ttf-google-sans
  adw-gtk-theme
  papirus-folders
  floorp-bin
  wlogout
)

OPTIONAL_NOTE="neovim btop rofi vesktop Steam Heroic Discord OBS (and other matugen-themed apps)"

# Stow packages
STOW_PACKAGES=(config local home)
declare -A STOW_TARGETS=(
  [config]="$HOME/.config"
  [local]="$HOME/.local"
  [home]="$HOME"
)

BACKUP_ROOT=""
CONFLICTS=()

# ---------------------------------------------------------------------------
# UI helpers
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_RED=$'\033[31m'
  C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'
  C_CYAN=$'\033[36m'
else
  C_RESET= C_BOLD= C_DIM= C_RED= C_GREEN= C_YELLOW= C_CYAN=
fi

info()  { printf '%s==>%s %s\n' "${C_CYAN}${C_BOLD}" "${C_RESET}" "$*"; }
ok()    { printf '%s==>%s %s\n' "${C_GREEN}${C_BOLD}" "${C_RESET}" "$*"; }
warn()  { printf '%s==>%s %s\n' "${C_YELLOW}${C_BOLD}" "${C_RESET}" "$*"; }
err()   { printf '%s==>%s %s\n' "${C_RED}${C_BOLD}" "${C_RESET}" "$*" >&2; }

ask() {
  # Default NO. Returns 0 only on y/yes.
  local prompt="$1"
  local reply=""
  if (( DRY_RUN )); then
    printf '%s[dry-run]%s would ask: %s -> skipping (no)\n' "${C_DIM}" "${C_RESET}" "$prompt"
    return 1
  fi
  printf '%s?%s %s [y/N] ' "${C_YELLOW}${C_BOLD}" "${C_RESET}" "$prompt"
  read -r reply || true
  case "${reply,,}" in
    y|yes) return 0 ;;
    *) return 1 ;;
  esac
}

die() {
  err "$*"
  exit 1
}

usage() {
  cat <<'EOF'
Usage: ./install.sh [--stow-only] [--dry-run] [-h|--help]

  --stow-only   Skip package install and service enable prompts
  --dry-run     Print planned actions; make no filesystem changes
  -h, --help    Show this help
EOF
}

# ---------------------------------------------------------------------------
# Args
# ---------------------------------------------------------------------------
parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --stow-only) STOW_ONLY=1 ;;
      --dry-run)   DRY_RUN=1 ;;
      -h|--help)   usage; exit 0 ;;
      *) die "Unknown option: $1 (try --help)" ;;
    esac
    shift
  done
}

# ---------------------------------------------------------------------------
# Preconditions
# ---------------------------------------------------------------------------
check_preconditions() {
  if [[ "$(id -u)" -eq 0 ]]; then
    die "Do not run as root. Run as your user; sudo is used only when needed."
  fi

  if [[ ! -f /etc/os-release ]]; then
    die "Cannot detect OS (/etc/os-release missing)."
  fi
  # shellcheck source=/dev/null
  . /etc/os-release
  if [[ "${ID:-}" != "arch" && "${ID_LIKE:-}" != *arch* ]]; then
    die "This installer targets Arch Linux (detected ID=${ID:-unknown})."
  fi

  for pkg in "${STOW_PACKAGES[@]}"; do
    [[ -d "$REPO_ROOT/$pkg" ]] || die "Missing package directory: $REPO_ROOT/$pkg"
  done

  if (( DRY_RUN )); then
    warn "Dry-run mode: no packages, backups, stows, or services will change."
  fi
}

# ---------------------------------------------------------------------------
# Packages
# ---------------------------------------------------------------------------
pkg_installed() {
  pacman -Q "$1" &>/dev/null
}

collect_missing() {
  local -n _src=$1
  local -n _dst=$2
  local p
  _dst=()
  for p in "${_src[@]}"; do
    if ! pkg_installed "$p"; then
      _dst+=("$p")
    fi
  done
}

find_aur_helper() {
  if command -v yay >/dev/null 2>&1; then
    echo yay
  elif command -v paru >/dev/null 2>&1; then
    echo paru
  else
    echo ""
  fi
}

# True if base-devel essentials for makepkg are present (makepkg alone is not enough —
# it ships with pacman; fakeroot/debugedit come from the base-devel group).
base_devel_ready() {
  command -v fakeroot >/dev/null 2>&1 \
    && command -v debugedit >/dev/null 2>&1 \
    && command -v gcc >/dev/null 2>&1 \
    && command -v make >/dev/null 2>&1
}

# Build and install paru from the AUR when no helper is present.
install_paru() {
  local build_dir=""
  local need_build_deps=0

  info "Neither yay nor paru found. paru is needed for AUR packages."

  if (( DRY_RUN )); then
    warn "[dry-run] Would ask to install paru from the AUR (git clone + makepkg)."
    return 1
  fi

  if ! ask "Install paru from the AUR now?"; then
    warn "Skipping paru install."
    return 1
  fi

  if ! base_devel_ready || ! pkg_installed git; then
    need_build_deps=1
  fi

  if (( need_build_deps )); then
    info "paru build requires the base-devel group and git (provides fakeroot, debugedit, gcc, …)."
    if ! ask "Install base-devel and git with pacman (--needed)?"; then
      warn "Cannot build paru without base-devel and git."
      return 1
    fi
    sudo pacman -S --needed --noconfirm base-devel git
    if ! base_devel_ready; then
      err "base-devel still incomplete after install (need fakeroot, debugedit, gcc, make)."
      return 1
    fi
  fi

  build_dir="$(mktemp -d "${TMPDIR:-/tmp}/qsDots-paru.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$build_dir'" RETURN

  info "Cloning paru AUR package…"
  git clone --depth=1 https://aur.archlinux.org/paru.git "$build_dir/paru" || {
    err "Failed to clone paru from the AUR."
    return 1
  }
  info "Building and installing paru (this may take a while)…"
  # Explicit status check: set -e is ignored when this function runs under `if`.
  if ! (cd "$build_dir/paru" && makepkg -si --needed --noconfirm); then
    err "paru makepkg failed."
    return 1
  fi

  if ! command -v paru >/dev/null 2>&1; then
    err "paru install finished but 'paru' is not on PATH."
    return 1
  fi

  ok "paru is installed."
  return 0
}

install_packages() {
  local missing_official=()
  local missing_aur=()
  local helper=""

  info "Checking required packages…"
  collect_missing OFFICIAL_PKGS missing_official
  collect_missing AUR_PKGS missing_aur

  if ((${#missing_official[@]} == 0)) && ((${#missing_aur[@]} == 0)); then
    ok "All required packages are already installed."
    return 0
  fi

  if ((${#missing_official[@]} > 0)); then
    info "Missing official packages (${#missing_official[@]}):"
    printf '  %s\n' "${missing_official[@]}"
  fi
  if ((${#missing_aur[@]} > 0)); then
    info "Missing AUR packages (${#missing_aur[@]}):"
    printf '  %s\n' "${missing_aur[@]}"
    helper="$(find_aur_helper)"
    if [[ -z "$helper" ]]; then
      warn "No AUR helper detected (yay/paru). Will offer to install paru if you continue."
    fi
  fi
  info "Optional (not auto-installed): ${OPTIONAL_NOTE}"

  if (( DRY_RUN )); then
    warn "[dry-run] Would ask to install the missing packages above."
    if ((${#missing_aur[@]} > 0)) && [[ -z "$(find_aur_helper)" ]]; then
      install_paru || true
    fi
    return 0
  fi

  if ! ask "Install missing packages now?"; then
    warn "Skipping package install. Stow may still proceed, but the shell may not run."
    return 0
  fi

  if ((${#missing_official[@]} > 0)); then
    info "Installing official packages with pacman…"
    sudo pacman -S --needed --noconfirm "${missing_official[@]}"
  fi

  if ((${#missing_aur[@]} > 0)); then
    helper="$(find_aur_helper)"
    if [[ -z "$helper" ]]; then
      if install_paru; then
        helper=paru
      else
        err "AUR packages need yay or paru. Install one, then re-run (or install these by hand):"
        printf '  %s\n' "${missing_aur[@]}" >&2
        die "Aborting AUR install step."
      fi
    fi
    info "Installing AUR packages with ${helper}…"
    "$helper" -S --needed --noconfirm "${missing_aur[@]}"
  fi

  ok "Package install finished."
}

# ---------------------------------------------------------------------------
# Vendored cursor theme (not an AUR package)
# ---------------------------------------------------------------------------
install_moga_cursors() {
  local zip="$REPO_ROOT/assets/Moga-White.zip"
  local dest="$HOME/.local/share/icons/Moga-White"
  local tmp=""
  local inner=""

  if [[ ! -f "$zip" ]]; then
    warn "Missing cursor archive: $zip — skipping Moga-White install."
    return 1
  fi

  if [[ -f "$dest/index.theme" ]]; then
    ok "Moga-White cursors already present at ${dest}"
    return 0
  fi

  info "Moga-White cursors are vendored at assets/Moga-White.zip"
  info "Install target: ${dest}"

  if (( DRY_RUN )); then
    warn "[dry-run] Would ask to extract Moga-White cursors into ${dest}"
    return 0
  fi

  if ! ask "Install Moga-White cursors to ~/.local/share/icons/?"; then
    warn "Skipping cursor install. Hyprland expects XCURSOR_THEME=Moga-White."
    return 1
  fi

  if ! command -v unzip >/dev/null 2>&1; then
    if ask "unzip is required — install it with pacman?"; then
      sudo pacman -S --needed --noconfirm unzip
    else
      err "Cannot extract cursors without unzip."
      return 1
    fi
  fi

  if [[ -e "$dest" || -L "$dest" ]]; then
    warn "Path exists but does not look like a complete Moga-White theme: $dest"
    if ! ask "Move it aside to ~/.qsDots-backup and replace with Moga-White?"; then
      warn "Left existing path unchanged."
      return 1
    fi
    BACKUP_ROOT="${BACKUP_ROOT:-$HOME/.qsDots-backup/$(date +%Y%m%d-%H%M%S)}"
    mkdir -p "$BACKUP_ROOT/local/share/icons"
    mv "$dest" "$BACKUP_ROOT/local/share/icons/Moga-White"
    info "Moved: $dest -> $BACKUP_ROOT/local/share/icons/Moga-White"
  fi

  tmp="$(mktemp -d "${TMPDIR:-/tmp}/qsDots-moga.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp'" RETURN

  info "Extracting Moga-White…"
  if ! unzip -q "$zip" -d "$tmp"; then
    err "Failed to unzip $zip"
    return 1
  fi

  # Archive layout: Moga-White/Moga-White/{cursors,index.theme,cursor.theme}
  if [[ -f "$tmp/Moga-White/Moga-White/index.theme" ]]; then
    inner="$tmp/Moga-White/Moga-White"
  elif [[ -f "$tmp/Moga-White/index.theme" ]]; then
    inner="$tmp/Moga-White"
  else
    err "Unexpected archive layout in $zip (no index.theme found)."
    return 1
  fi

  mkdir -p "$(dirname "$dest")"
  mv "$inner" "$dest"
  ok "Installed Moga-White cursors -> ${dest}"
}

# ---------------------------------------------------------------------------
# Services
# ---------------------------------------------------------------------------
unit_exists() {
  systemctl list-unit-files "$1" --no-legend 2>/dev/null | grep -q .
}

unit_active() {
  systemctl is-active --quiet "$1" 2>/dev/null
}

maybe_enable_services() {
  local units=()
  local u

  for u in NetworkManager.service bluetooth.service; do
    if unit_exists "$u" && ! unit_active "$u"; then
      units+=("$u")
    fi
  done

  if ((${#units[@]} == 0)); then
    return 0
  fi

  info "Inactive system services that qsDots usually wants enabled:"
  printf '  %s\n' "${units[@]}"

  if (( DRY_RUN )); then
    warn "[dry-run] Would ask to enable: ${units[*]}"
    return 0
  fi

  if ask "Enable and start these services now (systemctl enable --now)?"; then
    sudo systemctl enable --now "${units[@]}"
    ok "Enabled: ${units[*]}"
  else
    warn "Left services unchanged."
  fi
}

# ---------------------------------------------------------------------------
# Stow conflict detection / backup
# ---------------------------------------------------------------------------
# Resolve whether a destination path conflicts with a planned stow.
# Conflict = path exists AND is not already a symlink into this repo.
is_repo_symlink() {
  local dest="$1"
  [[ -L "$dest" ]] || return 1
  local resolved
  resolved="$(readlink -f "$dest" 2>/dev/null || true)"
  [[ -n "$resolved" && "$resolved" == "$REPO_ROOT"/* ]]
}

scan_package_conflicts() {
  local pkg="$1"
  local target="$2"
  local pkg_dir="$REPO_ROOT/$pkg"
  local rel dest

  while IFS= read -r -d '' rel; do
    dest="${target}/${rel}"
    if [[ -e "$dest" || -L "$dest" ]]; then
      if is_repo_symlink "$dest"; then
        continue
      fi
      # Directory that only exists as a container is fine for stow if empty of
      # conflicting children — but stow also fails on an existing non-symlink
      # file/dir at the leaf. Flag any existing path that isn't ours.
      CONFLICTS+=("$dest")
    fi
  done < <(cd "$pkg_dir" && find . -mindepth 1 \( -type f -o -type l \) -print0 | sed -z 's|^\./||')
}

scan_all_conflicts() {
  CONFLICTS=()
  local pkg
  for pkg in "${STOW_PACKAGES[@]}"; do
    scan_package_conflicts "$pkg" "${STOW_TARGETS[$pkg]}"
  done
}

print_stow_plan() {
  local pkg
  info "Planned stow operations:"
  for pkg in "${STOW_PACKAGES[@]}"; do
    printf '  stow -v -t %s %s\n' "${STOW_TARGETS[$pkg]}" "$pkg"
  done
  printf '%s\n' "${C_DIM}  (from ${REPO_ROOT})${C_RESET}"
}

print_conflicts() {
  local c
  if ((${#CONFLICTS[@]} == 0)); then
    ok "No stow conflicts detected."
    return 0
  fi
  warn "Found ${#CONFLICTS[@]} conflicting path(s) (already exist, not owned by this repo):"
  for c in "${CONFLICTS[@]}"; do
    printf '  %s\n' "$c"
  done
  warn "Notable paths often conflict: ~/.config/hypr, ~/.config/quickshell, ~/.local/state/quickshell, ~/.oh-my-zsh"
}

backup_conflicts() {
  local c rel dest_dir
  BACKUP_ROOT="${HOME}/.qsDots-backup/$(date +%Y%m%d-%H%M%S)"

  if (( DRY_RUN )); then
    warn "[dry-run] Would move conflicts into ${BACKUP_ROOT}/"
    return 0
  fi

  info "Backing up conflicts to ${BACKUP_ROOT}"
  mkdir -p "$BACKUP_ROOT"

  for c in "${CONFLICTS[@]}"; do
    # Preserve path relative to $HOME when under home; otherwise use absolute-ish key
    if [[ "$c" == "$HOME"/* ]]; then
      rel="${c#"$HOME"/}"
    else
      rel="${c#/}"
    fi
    dest_dir="$BACKUP_ROOT/$(dirname "$rel")"
    mkdir -p "$dest_dir"
    mv "$c" "$BACKUP_ROOT/$rel"
    info "Moved: $c -> $BACKUP_ROOT/$rel"
  done
  ok "Backup complete: $BACKUP_ROOT"
}

ensure_stow_parents() {
  if (( DRY_RUN )); then
    return 0
  fi
  mkdir -p "$HOME/.config" "$HOME/.local"
}

run_stow() {
  local pkg
  if ! command -v stow >/dev/null 2>&1; then
    die "stow is not installed. Install the 'stow' package and re-run."
  fi

  ensure_stow_parents

  for pkg in "${STOW_PACKAGES[@]}"; do
    info "Stowing ${pkg} -> ${STOW_TARGETS[$pkg]}"
    if (( DRY_RUN )); then
      warn "[dry-run] stow -v -t ${STOW_TARGETS[$pkg]} ${pkg}"
      continue
    fi
    if ! stow -v -t "${STOW_TARGETS[$pkg]}" "$pkg"; then
      die "stow failed for package '${pkg}'. Prior files (if backed up) are in ${BACKUP_ROOT:-<none>}."
    fi
  done
  ok "Stow finished."
}

handle_stow() {
  print_stow_plan
  scan_all_conflicts
  print_conflicts

  if ((${#CONFLICTS[@]} > 0)); then
    if (( DRY_RUN )); then
      warn "[dry-run] Would ask to back up conflicts, then ask to stow."
      print_stow_plan
      return 0
    fi
    if ! ask "Move conflicting paths to ~/.qsDots-backup/<timestamp>/ so stow can proceed?"; then
      warn "Conflicts left in place. Stow will likely fail — aborting before changes."
      return 1
    fi
    backup_conflicts
  fi

  if (( DRY_RUN )); then
    warn "[dry-run] Would ask for final stow confirmation."
    return 0
  fi

  if ! ask "Create symlinks with stow now?"; then
    warn "Skipped stow. No symlinks created."
    return 1
  fi

  run_stow
}

# ---------------------------------------------------------------------------
# Sample wallpaper -> ~/Pictures/wallpapers
# ---------------------------------------------------------------------------
seed_sample_wallpaper() {
  local src="$REPO_ROOT/sample_wallpaper.png"
  local wall_dir="$HOME/Pictures/wallpapers"
  local dest="$wall_dir/sample_wallpaper.png"
  local defaults="$HOME/.local/state/quickshell/defaults.json"
  local states="$HOME/.local/state/quickshell/states.json"

  if [[ ! -f "$src" ]]; then
    warn "Missing sample wallpaper: $src"
    return 1
  fi

  if [[ -f "$dest" ]]; then
    ok "Sample wallpaper already at ${dest}"
  else
    info "Sample wallpaper: ${src}"
    info "Install target: ${dest}"
    if (( DRY_RUN )); then
      warn "[dry-run] Would ask to copy sample wallpaper into ${wall_dir}"
    elif ask "Create ~/Pictures/wallpapers and copy sample_wallpaper.png?"; then
      mkdir -p "$wall_dir"
      cp -n "$src" "$dest"
      ok "Copied sample wallpaper -> ${dest}"
    else
      warn "Skipped sample wallpaper copy."
      return 1
    fi
  fi

  # Point quickshell at this directory (states.json is runtime; don't dirty defaults in git).
  if (( DRY_RUN )); then
    warn "[dry-run] Would set wallpaperDirectory to ${wall_dir} in states.json if needed"
    return 0
  fi

  mkdir -p "$(dirname "$states")"
  if [[ ! -f "$states" ]]; then
    if [[ -f "$defaults" ]]; then
      # Expand ~/Pictures/... or any prior absolute path to this user's wall_dir.
      sed -e "s|\"wallpaperDirectory\": \"[^\"]*\"|\"wallpaperDirectory\": \"${wall_dir}\"|" \
        "$defaults" >"$states"
    else
      printf '{\n    "wallpaperDirectory": "%s"\n}\n' "$wall_dir" >"$states"
    fi
    ok "Seeded ${states} with wallpaperDirectory=${wall_dir}"
  fi

  return 0
}

# ---------------------------------------------------------------------------
# First-run matugen colors (hyprland/quickshell require generated files)
# ---------------------------------------------------------------------------
bootstrap_matugen_colors() {
  local config="$HOME/.config/matugen/config.toml"
  local wallpaper="$HOME/Pictures/wallpapers/sample_wallpaper.png"
  local critical=(
    "$HOME/.config/hypr/colors.lua"
    "$HOME/.config/hypr/colors.conf"
    "$HOME/.local/state/quickshell/generated/colors.json"
  )
  local missing=()
  local f

  for f in "${critical[@]}"; do
    [[ -f "$f" ]] || missing+=("$f")
  done

  if ((${#missing[@]} == 0)); then
    ok "Matugen color files already present."
    return 0
  fi

  info "Missing generated color files (${#missing[@]}):"
  printf '  %s\n' "${missing[@]}"
  warn "Hyprland and quickshell need these before first launch."

  if [[ ! -f "$config" ]]; then
    err "matugen config not found at $config (did stow run?)."
    return 1
  fi
  if [[ ! -f "$wallpaper" ]]; then
    err "Seed wallpaper not found at $wallpaper (run wallpaper seed step first)."
    return 1
  fi
  if ! command -v matugen >/dev/null 2>&1; then
    err "matugen is not installed. Install it, then re-run to generate colors."
    return 1
  fi

  if (( DRY_RUN )); then
    warn "[dry-run] Would ask to generate colors from $wallpaper"
    return 0
  fi

  if ! ask "Generate initial matugen colors from sample_wallpaper.png (dark scheme)?"; then
    warn "Skipped color generation. Launching Hyprland/quickshell will likely fail until you run matugen."
    return 1
  fi

  mkdir -p "$HOME/.local/state/quickshell/generated" \
           "$HOME/.cache/matugen" \
           "$HOME/.config/kitty/themes"

  info "Running matugen (post-hooks for missing apps may warn; continuing)…"
  # Match Wallpapers.qml dark-scheme invocation. --continue-on-error lets
  # optional post_hooks (steam, kitty reload, awww, …) fail on a fresh box.
  if ! matugen \
      --config "$config" \
      --source-color-index 0 \
      --continue-on-error \
      --mode dark \
      image "$wallpaper"
  then
    err "matugen exited with an error."
    return 1
  fi

  missing=()
  for f in "${critical[@]}"; do
    [[ -f "$f" ]] || missing+=("$f")
  done
  if ((${#missing[@]} > 0)); then
    err "Still missing after matugen:"
    printf '  %s\n' "${missing[@]}" >&2
    return 1
  fi

  ok "Generated matugen colors for Hyprland, hyprlock, and quickshell."
}

# ---------------------------------------------------------------------------
# Post-install notes
# ---------------------------------------------------------------------------
print_notes() {
  cat <<EOF

${C_BOLD}Next steps${C_RESET}
  • qsDots runs as a ${C_BOLD}Hyprland${C_RESET} session. Log out and choose Hyprland
    at your display manager (Plasma/GNOME/etc. stay installed).
  • On Hyprland start, autostart launches: awww-daemon, qs (quickshell), hypridle, hyprsunset.
  • Sample wallpaper lives in ~/Pictures/wallpapers; matugen seeds colors from it
    at install. Change wallpapers later in the shell to regenerate.
  • Optional packages you may want later: ${OPTIONAL_NOTE}
EOF
  if [[ -n "$BACKUP_ROOT" ]]; then
    printf '  • Your previous files were moved to: %s\n' "$BACKUP_ROOT"
  fi
  printf '\n'
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
  parse_args "$@"
  check_preconditions

  info "qsDots installer"
  printf '  repo: %s\n' "$REPO_ROOT"
  printf '  home: %s\n' "$HOME"

  if (( ! STOW_ONLY )); then
    install_packages
    maybe_enable_services
  else
    info "Skipping package and service steps (--stow-only)."
  fi

  install_moga_cursors || true
  handle_stow || true
  seed_sample_wallpaper || true
  bootstrap_matugen_colors || true
  print_notes
}

main "$@"
