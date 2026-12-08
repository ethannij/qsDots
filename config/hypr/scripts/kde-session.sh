#!/usr/bin/env bash
# KDE Wayland session start. Hyprland does not use this; it starts from
# hyprland/autostart.lua. The desktop file that launches this script must be a
# regular file: systemd's autostart generator ignores symlinks.
set -euo pipefail

export PATH="/usr/local/bin:/usr/bin:/bin:${PATH:-}"

log() {
  mkdir -p "${HOME}/.local/state/qsDots"
  printf '%s %s\n' "$(date -Is)" "$*" >> "${HOME}/.local/state/qsDots/kde-session.log" || true
}

log "start desktop=${XDG_CURRENT_DESKTOP:-} session=${XDG_SESSION_DESKTOP:-}"

if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
  log "skip: Hyprland session"
  exit 0
fi

case ":${XDG_CURRENT_DESKTOP:-}:${XDG_SESSION_DESKTOP:-}:" in
  *KDE*|*kde*|*plasma*|*PLASMA*) ;;
  "") log "desktop unset, continuing" ;;
  *)
    log "skip: not a KDE session"
    exit 0
    ;;
esac

if ! pidof awww-daemon >/dev/null 2>&1; then
  if command -v awww-daemon >/dev/null 2>&1; then
    awww-daemon &
    log "started awww-daemon"
  else
    log "awww-daemon not installed"
  fi
fi

bash "${HOME}/.config/hypr/scripts/restore-wallpaper.sh" || log "restore-wallpaper failed"

if pgrep -x qs >/dev/null 2>&1; then
  log "qs already running"
  exit 0
fi

if ! command -v qs >/dev/null 2>&1; then
  log "qs not on PATH"
  exit 1
fi

log "exec qs"
exec qs
