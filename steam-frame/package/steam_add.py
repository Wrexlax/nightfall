#!/usr/bin/env python3
"""Puts Nightfall in the Steam library without Steam's debugging port.

SteamOS's own "Add to Steam" hands the running Steam a link,
steam://addnonsteamgame/<file>; this does the same with a launcher file that
carries Nightfall's name and icon. Steam's shortcuts.vdf is only read here,
never written: Steam keeps it.

    steam_add.py find  DEST NAME OLDNAME    print the entry's id, a tab and its name
    steam_add.py add   DEST NAME OLDNAME    the same, adding it first if needed
    steam_add.py art   DEST ID              copy the artwork into Steam's grid folder
    steam_add.py unart DEST ID              take that artwork out again

Exit codes: 0 ok; 1 not found; 4 no way to hand it to Steam; 5 handed over, but
Steam hasn't written it down yet. STEAM_ADD_WAIT is how long "add" waits (s).
"""
import glob
import os
import shutil
import struct
import subprocess
import sys
import time
from urllib.parse import quote

ART = (("capsule", "p"), ("header", ""), ("hero", "_hero"), ("logo", "_logo"))


def shortcut_files():
    home = os.path.expanduser("~")
    found = {}
    for root in (home + "/.local/share/Steam", home + "/.steam/steam"):
        for path in glob.glob(glob.escape(root) + "/userdata/*/config/shortcuts.vdf"):
            found[os.path.realpath(path)] = True
    return list(found)


def read_vdf(data):
    """Valve's binary key-values, as nested dicts with lower-case keys."""
    pos = 0

    def text():
        nonlocal pos
        end = data.index(b"\0", pos)
        out = data[pos:end].decode("utf-8", "replace")
        pos = end + 1
        return out

    def level():
        nonlocal pos
        out = {}
        while pos < len(data):
            kind = data[pos]
            pos += 1
            if kind == 8:
                break
            key = text().lower()
            if kind == 0:
                out[key] = level()
            elif kind == 1:
                out[key] = text()
            elif kind in (2, 3):
                out[key] = struct.unpack_from("<I", data, pos)[0]
                pos += 4
            elif kind == 7:
                out[key] = struct.unpack_from("<Q", data, pos)[0]
                pos += 8
            else:
                raise ValueError("unknown kind %d" % kind)
        return out

    return level()


def find(dest, name, old_name):
    """(id, its name in Steam), or None. The new name goes first."""
    best = None
    for path in shortcut_files():
        try:
            with open(path, "rb") as f:
                entries = read_vdf(f.read()).get("shortcuts", {})
        except (OSError, ValueError, IndexError, struct.error, AttributeError) as e:
            print("couldn't read %s: %s" % (path, e), file=sys.stderr)
            continue
        for entry in entries.values():
            if not isinstance(entry, dict) or not entry.get("appid"):
                continue
            title = entry.get("appname")
            runs = str(entry.get("exe", "")).strip('"') == dest + "/nightfall.sh"
            rank = 0 if title == name else 1 if title == old_name else 2 if runs else None
            if rank is not None and (best is None or rank < best[0]):
                best = (rank, entry["appid"], title or "")
    return best and best[1:]


def add(dest, name):
    launcher = dest + "/nightfall.desktop"
    with open(launcher, "w", encoding="utf-8") as f:
        f.write('[Desktop Entry]\nType=Application\nName=%s\nExec="%s/nightfall.sh"\nPath=%s\n'
                "Icon=%s/art/icon.png\nTerminal=false\n" % (name, dest, dest, dest))
    os.chmod(launcher, 0o755)
    env = {k: v for k, v in os.environ.items() if k != "LD_LIBRARY_PATH"}
    if shutil.which("steamos-add-to-steam"):
        command = ["steamos-add-to-steam", launcher]
    elif shutil.which("steam"):
        # Steam takes the link only when this empty file is there (it removes it).
        with open("/tmp/addnonsteamgamefile", "w"):
            pass
        command = ["steam", "steam://addnonsteamgame/" + quote(launcher, safe="")]
    else:
        return False
    print("handing it to Steam: " + command[0], file=sys.stderr)
    try:
        done = subprocess.run(command, env=env, timeout=20, stdin=subprocess.DEVNULL,
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return done.returncode == 0
    except subprocess.TimeoutExpired:
        return True
    except OSError:
        return False


def grid_files(dest, number):
    for path in shortcut_files():
        try:
            with open(path, "rb") as f:
                entries = read_vdf(f.read()).get("shortcuts", {})
            mine = any(e.get("appid") == number for e in entries.values())
        except (OSError, ValueError, IndexError, struct.error, AttributeError):
            continue
        if mine:
            for name, tail in ART:
                yield "%s/art/%s.png" % (dest, name), "%s/grid/%d%s.png" % (os.path.dirname(path), number, tail)


def same(a, b):
    try:
        with open(a, "rb") as f, open(b, "rb") as g:
            return f.read() == g.read()
    except OSError:
        return False


def main(argv):
    if len(argv) == 5 and argv[1] in ("find", "add"):
        what, dest, name, old_name = argv[1:]
        hit = find(dest, name, old_name)
        if hit is None and what == "add":
            if not add(dest, name):
                return 4
            until = time.monotonic() + float(os.environ.get("STEAM_ADD_WAIT", "15"))
            while hit is None and time.monotonic() < until:
                time.sleep(0.5)
                hit = find(dest, name, old_name)
            if hit is None:
                return 5
        if hit is None:
            return 1
        print("%d\t%s" % hit)
        return 0
    if len(argv) == 4 and argv[1] in ("art", "unart"):
        copied = 0
        for source, target in grid_files(argv[2], int(argv[3])):
            if argv[1] == "unart":
                if same(source, target):
                    os.remove(target)
            elif os.path.exists(source):
                os.makedirs(os.path.dirname(target), exist_ok=True)
                if not same(source, target):
                    shutil.copyfile(source, target)
                copied += 1
        return 0 if copied or argv[1] == "unart" else 1
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
