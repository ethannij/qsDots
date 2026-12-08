#!/usr/bin/env bash
# Restore the last awww wallpaper, or fall back to matugen's path / sample.
set -euo pipefail

# Wait for awww-daemon socket (started just before this on hyprland.start).
ready=0
for _ in $(seq 1 50); do
  if awww query &>/dev/null; then
    ready=1
    break
  fi
  sleep 0.1
done
if (( ! ready )); then
  echo "restore-wallpaper: awww-daemon not ready" >&2
  exit 1
fi

# Prefer awww's own cache (set by a previous successful `awww img` / matugen).
if awww restore &>/dev/null; then
  bash "${HOME}/.config/hypr/scripts/sync-plasma-wallpaper.sh" || true
  exit 0
fi

wallpaper=""
colors="${HOME}/.local/state/quickshell/generated/colors.json"
if [[ -f "$colors" ]] && command -v python3 >/dev/null 2>&1; then
  wallpaper="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("wallpaper","") or "")' "$colors" 2>/dev/null || true)"
fi

if [[ -z "$wallpaper" || ! -f "$wallpaper" ]]; then
  wallpaper="${HOME}/Pictures/wallpapers/sample_wallpaper.png"
fi

if [[ ! -f "$wallpaper" ]]; then
  echo "restore-wallpaper: no wallpaper found" >&2
  exit 1
fi

awww img \
  --transition-type simple \
  --transition-step 255 \
  "$wallpaper"
bash "${HOME}/.config/hypr/scripts/sync-plasma-wallpaper.sh" "$wallpaper" || true
