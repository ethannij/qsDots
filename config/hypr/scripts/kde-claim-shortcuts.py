#!/usr/bin/env python3
"""Take qsDots chords away from whichever Plasma action already owns them.

KGlobalAccel keeps the first owner of a chord and drops the new one. Writing a
second Meta+L entry does not replace Lock Session, KRunner, Grid View, or
Spectacle. This clears those active chords (defaults stay, so System Settings
can restore them) and reloads the shortcut service so the new owners stick.
"""

from __future__ import annotations

import os
import subprocess
import sys

MOD_ORDER = ("Meta", "Ctrl", "Alt", "Shift")
MOD_MAP = {
    "meta": "Meta",
    "super": "Meta",
    "win": "Meta",
    "ctrl": "Ctrl",
    "control": "Ctrl",
    "alt": "Alt",
    "shift": "Shift",
}
UNIT = "plasma-kglobalaccel.service"


def normalize(chord: str) -> str:
    parts = [part for part in chord.strip().split("+") if part]
    if not parts or parts[0].lower() == "none":
        return "none"
    mods: list[str] = []
    key = parts[-1]
    for part in parts[:-1]:
        mapped = MOD_MAP.get(part.lower())
        if mapped is None:
            key = "+".join(parts[parts.index(part) :])
            break
        mods.append(mapped)
    if len(key) == 1:
        key = key.upper()
    elif key.lower() == "space":
        key = "Space"
    elif len(key) > 1 and key[0] in "fF" and key[1:].isdigit():
        key = "F" + key[1:]
    ordered = sorted(set(mods), key=MOD_ORDER.index)
    return "+".join([*ordered, key])


def unescape(value: str) -> str:
    out: list[str] = []
    index = 0
    mapping = {"t": "\t", "n": "\n", "r": "\r", "\\": "\\", ",": ",", "s": " "}
    while index < len(value):
        if value[index] == "\\" and index + 1 < len(value):
            out.append(mapping.get(value[index + 1], value[index + 1]))
            index += 2
            continue
        out.append(value[index])
        index += 1
    return "".join(out)


def is_ours(group: list[str]) -> bool:
    return any(part.startswith("qsdots-") for part in group)


def strip_active(logical: str, wanted: set[str]) -> tuple[str, list[str]] | None:
    parts = logical.split(",", 2)
    if len(parts) < 3:
        return None
    active, default, friendly = parts
    tokens = [token for token in active.split("\t")]
    removed = [token for token in tokens if token and token.lower() != "none" and normalize(token) in wanted]
    if not removed:
        return None
    kept = [token for token in tokens if token and token.lower() != "none" and normalize(token) not in wanted]
    new_active = "\t".join(kept) if kept else "none"
    return f"{new_active},{default},{friendly}", removed


def read_groups(path: str) -> list[tuple[list[str], list[tuple[str, str]]]]:
    if not os.path.exists(path):
        return []
    groups: list[tuple[list[str], list[tuple[str, str]]]] = []
    current: list[str] | None = None
    entries: list[tuple[str, str]] = []
    with open(path, encoding="utf-8", errors="replace") as handle:
        for line in handle:
            raw = line.rstrip("\n")
            if raw.startswith("[") and raw.endswith("]") and "=" not in raw:
                if current is not None:
                    groups.append((current, entries))
                current = raw[1:-1].split("][")
                entries = []
                continue
            if current is None or "=" not in raw or raw.startswith("#") or raw.startswith(";"):
                continue
            key, value = raw.split("=", 1)
            entries.append((key, value))
    if current is not None:
        groups.append((current, entries))
    return groups


def kwrite(path: str, group: list[str], key: str, value: str) -> None:
    command = ["kwriteconfig6", "--file", path]
    for part in group:
        command.extend(["--group", part])
    command.extend(["--key", key, value])
    subprocess.run(command, check=True)


def claim_in_file(path: str, specs: list[tuple[str, str, str]]) -> list[str]:
    wanted = {normalize(keys) for _desktop_id, _name, keys in specs}
    notes: list[str] = []
    for group, entries in read_groups(path):
        if is_ours(group):
            continue
        label = "/".join(group)
        for key, raw_value in entries:
            if key.startswith("_k_"):
                continue
            updated = strip_active(unescape(raw_value), wanted)
            if updated is None:
                continue
            new_value, removed = updated
            kwrite(path, group, key, new_value)
            kept = new_value.split(",", 1)[0].replace("\t", ", ")
            notes.append(f"Cleared {', '.join(removed)} from {label} / {key} (now {kept}).")
    for desktop_id, name, keys in specs:
        group = ["services", f"{desktop_id}.desktop"]
        kwrite(path, group, "_launch", f"{keys},{keys},{name}")
        kwrite(path, group, "_k_friendly_name", name)
    return notes


def systemctl(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["systemctl", "--user", *args],
        check=False,
        capture_output=True,
        text=True,
        timeout=20,
    )


def reload_kglobalaccel(edit) -> bool:
    if not os.environ.get("XDG_RUNTIME_DIR"):
        edit()
        print("No user service manager; shortcuts apply on the next login.")
        return False
    loaded = systemctl("show", "-p", "LoadState", "--value", UNIT)
    if loaded.returncode != 0 or loaded.stdout.strip() in ("", "not-found"):
        edit()
        print("plasma-kglobalaccel.service is not installed; shortcuts apply on the next login.")
        return False
    masked = systemctl("mask", "--runtime", "--now", UNIT)
    if masked.returncode != 0:
        edit()
        detail = (masked.stderr or masked.stdout).strip()
        print(f"Could not pause KDE's shortcut service ({detail}). Log out once so the new chords load.")
        return False
    try:
        edit()
    finally:
        systemctl("unmask", "--runtime", UNIT)
        started = systemctl("start", UNIT)
    if started.returncode != 0:
        detail = (started.stderr or started.stdout).strip()
        print(f"Shortcuts were written, but the shortcut service did not start ({detail}). Log out and back in.")
        return False
    return True


def parse_args(argv: list[str]) -> tuple[str, bool, list[tuple[str, str, str]]]:
    config = os.path.expanduser("~/.config/kglobalshortcutsrc")
    reload = True
    specs: list[tuple[str, str, str]] = []
    index = 0
    while index < len(argv):
        arg = argv[index]
        if arg == "--config":
            index += 1
            config = argv[index]
        elif arg == "--no-reload":
            reload = False
        else:
            desktop_id, name, keys, _command = arg.split("|", 3)
            specs.append((desktop_id, name, keys))
        index += 1
    if not specs:
        raise SystemExit("kde-claim-shortcuts.py needs id|name|keys|command arguments")
    return config, reload, specs


def main(argv: list[str]) -> int:
    config, reload, specs = parse_args(argv)
    parent = os.path.dirname(config)
    if parent:
        os.makedirs(parent, exist_ok=True)

    def edit() -> None:
        for note in claim_in_file(config, specs):
            print(note)

    if reload:
        reloaded = reload_kglobalaccel(edit)
    else:
        edit()
        reloaded = False
    chords = ", ".join(keys for _desktop_id, _name, keys in specs)
    if reloaded:
        print(f"KDE is using the qsDots chords: {chords}")
    else:
        print(f"Wrote qsDots chords ({chords}). Log out of KDE once if a key still does something else.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
