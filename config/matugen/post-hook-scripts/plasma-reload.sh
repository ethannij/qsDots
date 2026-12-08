#!/usr/bin/env bash
# Apply Matugen.colors to the running Plasma session.
# plasma-apply-colorscheme exits without writing when the scheme name is
# already Matugen, so a later mode switch never repaints. Point the name
# somewhere else first, then apply, so the session reloads the new colors.
# Hyprland never reaches the apply.
set -euo pipefail

case ":${XDG_CURRENT_DESKTOP:-}:" in
  *KDE*|*kde*) ;;
  *) exit 0 ;;
esac

command -v plasma-apply-colorscheme >/dev/null 2>&1 || exit 0

if command -v kwriteconfig6 >/dev/null 2>&1; then
  kwriteconfig6 --file kdeglobals --group General --key ColorScheme MatugenPending
fi

plasma-apply-colorscheme Matugen
