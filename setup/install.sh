#!/usr/bin/env bash
# Install the full macOS-style Omarchy setup from this repo:
#   dock + menu bar + widgets, Hyprland wiring, themes, helper scripts and hooks.
#
# Every existing file it replaces is copied first to
# ~/.config/omarchy/.setup-backup-<timestamp>/ so uninstall.sh can put it back.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FILES="$REPO_DIR/setup/files"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
OMARCHY="$CONFIG/omarchy"
DOCK_DIR="$CONFIG/quickshell/classic-dock"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_ROOT="$OMARCHY/.setup-backup-$STAMP"

DRY_RUN=0
NO_RESTART=0

usage() {
  cat <<'EOF'
Usage: setup/install.sh [options]

Options:
  --dry-run      Show what would be installed, change nothing
  --no-restart   Do not reload Hyprland or restart the Omarchy shell
  -h, --help     Show this help

Installs into $XDG_CONFIG_HOME (default ~/.config) and ~/.local.
Existing files are backed up to ~/.config/omarchy/.setup-backup-<timestamp>/.
EOF
}

while (($#)); do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --no-restart) NO_RESTART=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

# True when a quickshell process is actually running this dock checkout. Matching
# on the process name + argv avoids also matching scripts whose path contains
# "quickshell/classic-dock" (install.sh, uninstall.sh, a shell running them).
dock_running() {
  local pid
  for pid in $(pgrep -u "$UID" -x quickshell 2>/dev/null || true); do
    if tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -Fq -- "$DOCK_DIR"; then
      return 0
    fi
  done
  return 1
}

log()  { printf '\033[36m→\033[0m %s\n' "$*"; }
ok()   { printf '\033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '\033[33m⚠\033[0m %s\n' "$*"; }
die()  { printf '\033[31m✗\033[0m %s\n' "$*" >&2; exit 1; }

shopt -s nullglob

[[ -d $FILES ]] || die "Payload missing: $FILES"

if ((!DRY_RUN)); then
  mkdir -p "$BACKUP_ROOT"
fi

backup_path() {
  local path="$1"
  [[ -e $path || -L $path ]] || return 0
  local rel="${path#"$HOME"/}"
  local dest="$BACKUP_ROOT/$rel"
  if ((DRY_RUN)); then
    log "would back up $path"
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  cp -a "$path" "$dest"
}

# Copy a directory tree, overwriting files. Excluded files are left alone so a
# user's own *.bak / __pycache__ do not disappear on reinstall.
install_tree() {
  local src="$1" dst="$2"
  backup_path "$dst"
  if ((DRY_RUN)); then
    log "would sync $src/ -> $dst/"
    return 0
  fi
  mkdir -p "$dst"
  rsync -a --exclude '*.bak*' --exclude '__pycache__' "$src/" "$dst/"
  ok "$dst"
}

install_file() {
  local src="$1" dst="$2" mode="${3:-644}"
  backup_path "$dst"
  if ((DRY_RUN)); then
    log "would install $dst"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  install -m "$mode" "$src" "$dst"
  ok "$dst"
}

# --- preflight ------------------------------------------------------------
log "Checking dependencies..."
for cmd in rsync quickshell python3; do
  command -v "$cmd" >/dev/null 2>&1 || warn "required command not found: $cmd"
done
command -v omarchy >/dev/null 2>&1 || warn "omarchy command not found — is this an Omarchy install?"
[[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] || warn "Hyprland is not running in this shell; configs are installed but not reloaded"

# --- dock -----------------------------------------------------------------
if [[ "$(realpath -m "$REPO_DIR")" != "$(realpath -m "$DOCK_DIR")" ]]; then
  log "Installing the dock..."
  backup_path "$DOCK_DIR"
  if ((DRY_RUN)); then
    log "would sync $REPO_DIR/ -> $DOCK_DIR/ (dock files only)"
  else
    mkdir -p "$DOCK_DIR"
    rsync -a --exclude '.git' --exclude 'setup' --exclude '.agents' \
          --exclude '.codex' --exclude '.aws' --exclude '*.bak*' \
          --exclude '__pycache__' "$REPO_DIR/" "$DOCK_DIR/"
    ok "$DOCK_DIR"
  fi
else
  ok "Dock already lives in $DOCK_DIR (running from the live checkout)"
fi

# --- shell plugins --------------------------------------------------------
log "Installing shell plugins..."
for src in "$FILES"/omarchy/plugins/*/; do
  install_tree "$src" "$OMARCHY/plugins/$(basename "$src")"
done
backup_path "$OMARCHY/plugins/macos.bar"
if ((DRY_RUN)); then
  log "would sync $REPO_DIR/bar/ -> $OMARCHY/plugins/macos.bar/"
else
  mkdir -p "$OMARCHY/plugins/macos.bar"
  # bar/plugins and shell-bar.example.json are repo docs/sources, not part of
  # the installed plugin; the widgets themselves come from setup/files.
  rsync -a --exclude 'plugins' --exclude 'shell-bar.example.json' \
        --exclude '*.bak*' --exclude '__pycache__' \
        "$REPO_DIR/bar/" "$OMARCHY/plugins/macos.bar/"
  ok "$OMARCHY/plugins/macos.bar"
fi

# --- shell config ---------------------------------------------------------
log "Installing shell.json and menu extensions..."
install_file "$FILES/omarchy/shell.json" "$OMARCHY/shell.json"
install_file "$FILES/omarchy/extensions/omarchy-menu.jsonc" "$OMARCHY/extensions/omarchy-menu.jsonc"

# --- themes ---------------------------------------------------------------
log "Installing themes..."
for src in "$FILES"/omarchy/themes/*/; do
  install_tree "$src" "$OMARCHY/themes/$(basename "$src")"
done

# --- Hyprland -------------------------------------------------------------
log "Installing Hyprland wiring (autostart, bindings, look'n'feel)..."
for f in autostart.lua bindings.lua looknfeel.lua; do
  install_file "$FILES/hypr/$f" "$CONFIG/hypr/$f"
done

# --- scripts + hooks ------------------------------------------------------
log "Installing helper scripts..."
for f in omarchy-theme-toggle-light-dark omarchy-wallpaper-colors-update \
         omarchy-wallpaper-colors-watch omarchy-agent-usage-opencode live-wallpaper; do
  install_file "$FILES/bin/$f" "$HOME/.local/bin/$f" 755
done

install_file "$FILES/share/live-wallpaper/live_wallpaper.py" \
             "$DATA/live-wallpaper/live_wallpaper.py"
install_file "$FILES/omarchy/hooks/post-boot.d/omarchy-wallpaper-colors" \
             "$OMARCHY/hooks/post-boot.d/omarchy-wallpaper-colors" 755

# --- apply ----------------------------------------------------------------
if ((!NO_RESTART)) && [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
  log "Reloading Hyprland and the Omarchy shell..."
  if ((DRY_RUN)); then
    log "would run: hyprctl reload"
  else
    hyprctl reload >/dev/null 2>&1 || warn "hyprctl reload failed"
  fi
  if command -v omarchy >/dev/null 2>&1; then
    if ((DRY_RUN)); then
      log "would run: omarchy restart shell"
    else
      omarchy restart shell >/dev/null 2>&1 || warn "omarchy restart shell failed"
    fi
  fi
  if ((!DRY_RUN)) && ! dock_running; then
    setsid quickshell -n -p "$DOCK_DIR" >/dev/null 2>&1 &
  fi
fi

# --- optional features ----------------------------------------------------
optional=(inotifywait mpvpaper sensors nmcli iw fprintd-enroll)
missing=()
for cmd in "${optional[@]}"; do
  command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
python3 -c 'import PIL' >/dev/null 2>&1 || missing+=("python-pillow")
if ((${#missing[@]})); then
  warn "Optional dependencies not installed: ${missing[*]}"
  warn "  inotify-tools -> wallpaper palette watcher; python-pillow -> palette extraction"
  warn "  mpvpaper -> video wallpaper; lm_sensors -> temp widget; networkmanager/iw -> network widget"
  warn "  fprintd -> fingerprint unlock (thriller.lock)"
fi

if ((DRY_RUN)); then
  echo
  log "Dry run complete. Nothing was changed."
else
  echo
  ok "Done. Backups of replaced files: $BACKUP_ROOT"
  log "Log out and back in if the dock or bar do not appear."
fi
