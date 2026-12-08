#!/usr/bin/env bash
# Plasma redraws the wallpaper stored in its desktop config (on a timer, on
# screen changes, and when the slideshow advances). awww does not update that
# config, so KDE snaps back to the previous image. Tell Plasma to use the same
# file awww is showing. Hyprland returns before any Plasma command.
set -euo pipefail

case ":${XDG_CURRENT_DESKTOP:-}:" in
  *KDE*|*kde*) ;;
  *) exit 0 ;;
esac

command -v plasma-apply-wallpaperimage >/dev/null 2>&1 || exit 0

image="${1:-}"

if [[ -z "$image" ]]; then
  image="$(awww query 2>/dev/null | sed -n 's/.*currently displaying: image: //p' | head -n1 || true)"
fi

if [[ -z "$image" || ! -f "$image" ]]; then
  colors="${HOME}/.local/state/quickshell/generated/colors.json"
  if [[ -f "$colors" ]] && command -v python3 >/dev/null 2>&1; then
    image="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("wallpaper") or "")' "$colors" 2>/dev/null || true)"
  fi
fi

[[ -n "$image" && -f "$image" ]] || exit 0

plasma-apply-wallpaperimage --fill-mode preserveAspectCrop "$image"
