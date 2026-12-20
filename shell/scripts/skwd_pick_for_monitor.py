#!/usr/bin/env python3
"""Open skwd-wall picker for a single monitor and keep other monitors' wallpapers intact."""

import json
import os
import signal
import subprocess
import sys
import time

PID_FILE = "/tmp/caelestia-skwd-pick.pid"


def run_json(cmd):
    try:
        out = subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL, timeout=3)
        return json.loads(out)
    except Exception:
        return None


def get_outputs_map():
    data = run_json(["skwd-helm", "current", "--json"])
    if not data or not isinstance(data.get("outputs"), list):
        return {}
    res = {}
    for o in data["outputs"]:
        name = o.get("name") or o.get("target")
        val = o.get("current") or o.get("path") or ""
        if name:
            res[name] = val
    return res


def ensure_ui_open():
    if run_json(["skwd-helm", "ui", "state"]) is None:
        cmd = "command -v skwd-wall-v2 >/dev/null 2>&1 && setsid skwd-wall-v2 </dev/null >/dev/null 2>&1 || setsid skwd-wall </dev/null >/dev/null 2>&1"
        subprocess.Popen(["sh", "-c", cmd], start_new_session=True)
        for _ in range(30):
            time.sleep(0.1)
            if run_json(["skwd-helm", "ui", "state"]) is not None:
                break
    subprocess.run(["skwd-helm", "ui", "show"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def kill_previous():
    try:
        old_pid = int(open(PID_FILE).read().strip())
        if old_pid != os.getpid():
            os.kill(old_pid, signal.SIGTERM)
    except Exception:
        pass
    try:
        with open(PID_FILE, "w") as f:
            f.write(str(os.getpid()))
    except Exception:
        pass


def main():
    if len(sys.argv) < 2 or not sys.argv[1]:
        return
    target = sys.argv[1]
    kill_previous()

    before = get_outputs_map()
    saved_others = {k: v for k, v in before.items() if k != target and v}
    target_before = before.get(target, "")

    ensure_ui_open()

    if not saved_others:
        return

    deadline = time.monotonic() + 180.0
    saw_open = False

    while time.monotonic() < deadline:
        time.sleep(0.25)
        now = get_outputs_map()
        changed = (now.get(target, "") != target_before) or any(
            now.get(k, "") != v for k, v in saved_others.items()
        )
        if changed:
            time.sleep(0.15)
            now = get_outputs_map()
            for other, old_val in saved_others.items():
                if now.get(other, "") != old_val:
                    subprocess.run(
                        ["skwd-helm", "apply", old_val, "-o", other],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                    )
            return

        st = run_json(["skwd-helm", "ui", "state"])
        if isinstance(st, dict):
            vis = st.get("visible", st.get("shown", True))
            if vis:
                saw_open = True
            elif saw_open:
                return


if __name__ == "__main__":
    main()
