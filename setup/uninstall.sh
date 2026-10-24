#!/usr/bin/env bash
# Remove the setup installed by setup/install.sh and restore the files it
# replaced (from the newest ~/.config/omarchy/.setup-backup-* directory).
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FILES="$REPO_DIR/setup/files"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
OMARCHY="$CONFIG/omarchy"
DOCK_DIR="$CONFIG/quickshell/classic-dock"

DRY_RUN=0
NO_RESTART=0

usage() {
  cat <<'EOF'
Usage: setup/uninstall.sh [options]

Options:
  --dry-run      Show what would be removed, change nothing
  --no-restart   Do not reload Hyprland or restart the Omarchy shell
  -h, --help     Show this help

Removes the dock, the plugins/shell.json/themes/scripts/hooks installed by
setup/install.sh, then restores the newest .setup-backup-* snapshot.
Hyprland config files are only restored from that snapshot; without one they
are left untouched (they are never deleted).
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

# PIDs of quickshell processes running this dock checkout (never matches
# scripts whose own path merely contains "quickshell/classic-dock").
dock_pids() {
  local pid
  for pid in $(pgrep -u "$UID" -x quickshell 2>/dev/null || true); do
    if tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -Fq -- "$DOCK_DIR"; then
      echo "$pid"
    fi
  done
}

log()  { printf '\033[36m→\033[0m %s\n' "$*"; }
ok()   { printf '\033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '\033[33m⚠\033[0m %s\n' "$*"; }

shopt -s nullglob

remove_path() {
  local path="$1"
  [[ -e $path || -L $path ]] || return 0
  if ((DRY_RUN)); then
    log "would remove $path"
    return 0
  fi
  rm -rf -- "$path"
  ok "removed $path"
}

PLUGINS=(macos.bar macos.tray macos.active-app omarchylight.menu
         thriller.lock thriller.netactivity thriller.network
         thriller.running-apps thriller.templimit thriller.temps thriller.wifiqr)

pids="$(dock_pids)"
if ((!DRY_RUN)) && [[ -n $pids ]]; then
  log "Stopping the dock..."
  # shellcheck disable=SC2086
  kill $pids 2>/dev/null || true
fi

log "Removing installed plugins..."
for id in "${PLUGINS[@]}"; do
  remove_path "$OMARCHY/plugins/$id"
done

log "Removing the dock checkout..."
remove_path "$DOCK_DIR"

log "Removing scripts, theme overlays, hook and shell.json..."
for f in omarchy-theme-toggle-light-dark omarchy-wallpaper-colors-update \
         omarchy-wallpaper-colors-watch omarchy-agent-usage-opencode live-wallpaper; do
  remove_path "$HOME/.local/bin/$f"
done
remove_path "$DATA/live-wallpaper"
remove_path "$OMARCHY/hooks/post-boot.d/omarchy-wallpaper-colors"
remove_path "$OMARCHY/extensions/omarchy-menu.jsonc"
remove_path "$OMARCHY/themes/catppuccin"
remove_path "$OMARCHY/themes/catppuccin-latte"
remove_path "$OMARCHY/themes/vantablack"
remove_path "$OMARCHY/shell.json"

# --- restore --------------------------------------------------------------
backup="$(ls -dt "$OMARCHY"/.setup-backup-* 2>/dev/null | head -n1 || true)"
if [[ -n $backup && -d $backup ]]; then
  log "Restoring files from $backup..."
  if ((DRY_RUN)); then
    log "would restore $backup -> $HOME"
  else
    (cd "$backup" && find . -mindepth 1 -maxdepth 1 -print0 |
      while IFS= read -r -d '' entry; do
        cp -a -- "$entry" "$HOME/"
      done)
    ok "restored user files"
  fi
else
  warn "No .setup-backup-* snapshot found — Hyprland files were left untouched."
  warn "Run 'omarchy refresh shell' if the shell needs defaults back."
fi

if ((!NO_RESTART)) && [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
  log "Reloading Hyprland and the Omarchy shell..."
  hyprctl reload >/dev/null 2>&1 || warn "hyprctl reload failed"
  if command -v omarchy >/dev/null 2>&1; then
    omarchy restart shell >/dev/null 2>&1 || warn "omarchy restart shell failed"
  fi
fi

if ((DRY_RUN)); then
  echo
  log "Dry run complete. Nothing was changed."
else
  echo
  ok "Uninstall complete."
fi
