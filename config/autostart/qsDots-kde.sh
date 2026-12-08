#!/usr/bin/env bash
# KDE Wayland session start. Hyprland does not use this; it starts from
# hyprland/autostart.lua. OnlyShowIn=KDE on the desktop file is the first guard.
set -euo pipefail

case ":${XDG_CURRENT_DESKTOP:-}:" in
  *KDE*|*kde*) ;;
  *) exit 0 ;;
esac

if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
  exit 0
fi

if ! pidof awww-daemon >/dev/null 2>&1; then
  awww-daemon &
fi

bash "${HOME}/.config/hypr/scripts/restore-wallpaper.sh" || true

if pgrep -x qs >/dev/null 2>&1; then
  exit 0
fi

exec qs
