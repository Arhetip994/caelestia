#!/usr/bin/env python3
"""
Fast local Steam download tracker for Caelestia Dynamic Island.
Scans all Steam library folders from libraryfolders.vdf and checks appmanifest_*.acf
for active downloads/updates. Zero API keys, ~2ms runtime.
"""

import glob
import json
import os
import re


def discover_steamapps_dirs() -> list[str]:
    roots = [
        os.path.expanduser("~/.local/share/Steam/steamapps"),
        os.path.expanduser("~/.steam/steam/steamapps"),
    ]
    found = []
    seen = set()

    def add_dir(p: str):
        real = os.path.realpath(p)
        if os.path.isdir(real) and real not in seen:
            seen.add(real)
            found.append(real)

    for r in roots:
        add_dir(r)
        vdf = os.path.join(r, "libraryfolders.vdf")
        if os.path.isfile(vdf):
            try:
                text = open(vdf, "r", encoding="utf-8", errors="ignore").read()
                for m in re.finditer(r'"path"\s+"([^"]+)"', text):
                    lib = m.group(1).replace("\\\\", "/")
                    add_dir(os.path.join(lib, "steamapps"))
            except Exception:
                pass
    return found


def parse_manifest(path: str) -> dict | None:
    try:
        text = open(path, "r", encoding="utf-8", errors="ignore").read()
    except Exception:
        return None

    def get_val(key: str) -> str:
        m = re.search(rf'"{key}"\s+"([^"]*)"', text)
        return m.group(1) if m else ""

    try:
        state_flags = int(get_val("StateFlags") or "0")
        to_dl = int(get_val("BytesToDownload") or "0")
        dled = int(get_val("BytesDownloaded") or "0")
        to_stage = int(get_val("BytesToStage") or "0")
        staged = int(get_val("BytesStaged") or "0")
    except ValueError:
        return None

    # Active download/update bits in Steam StateFlags:
    # 1024 = UpdateRunning, 2 = UpdateRequired, 256 = UpdateStarted, 2048 = Preallocating
    is_downloading = bool(state_flags & (1024 | 256)) or (to_dl > 0 and dled < to_dl and (state_flags != 4))
    if not is_downloading:
        return None

    total = to_dl if to_dl > 0 else to_stage
    done = dled if to_dl > 0 else staged
    if total <= 0:
        return None

    pct = max(0.0, min(100.0, (done / total) * 100.0))
    name = get_val("name") or ("App " + get_val("appid"))
    return {
        "active": True,
        "name": name,
        "percent": round(pct, 1),
        "downloaded": done,
        "total": total,
    }


def main():
    candidates = []
    for d in discover_steamapps_dirs():
        for mf in glob.glob(os.path.join(d, "appmanifest_*.acf")):
            res = parse_manifest(mf)
            if res:
                candidates.append((os.path.getmtime(mf), res))

    if not candidates:
        print(json.dumps({"active": False}))
        return

    # Pick the most recently updated active manifest
    candidates.sort(key=lambda x: x[0], reverse=True)
    print(json.dumps(candidates[0][1], ensure_ascii=False))


if __name__ == "__main__":
    main()
