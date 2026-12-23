#!/usr/bin/env python3
"""
Reliable Russian/English TTS speaker for Antigravity Companion.
1. Tries edge-tts (Microsoft Neural voices: Dmitry / Svetlana) with a fast 5s timeout.
2. Automatically falls back to gTTS (Google TTS, ru) if edge-tts WebSocket drops (1006).
Plays via mpv/ffplay and cancels any prior utterance so speech never overlaps.
"""

import os
import re
import shutil
import subprocess
import sys
import tempfile


def clean_for_speech(text: str) -> str:
    s = (text or "").strip()
    s = re.sub(r"```[\s\S]*?```", " код ", s)
    s = re.sub(r"`([^`]+)`", r"\1", s)
    s = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", s)
    s = re.sub(r"\[(ACTION|CMD):[^\]]+\]", "", s, flags=re.I)
    s = re.sub(r"[*_~#>]", "", s)
    s = re.sub(r"https?://\S+", "ссылка", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s[:450]


def find_venv_bin(name: str) -> str:
    for c in (
        os.path.expanduser(f"~/.local/share/caelestia-tts/bin/{name}"),
        os.path.expanduser(f"~/.local/bin/{name}"),
        shutil.which(name) or "",
    ):
        if c and os.path.isfile(c) and os.access(c, os.X_OK):
            return c
    return ""


def play_audio(path: str) -> None:
    if shutil.which("mpv"):
        subprocess.run(["mpv", "--no-video", "--really-quiet", "--no-terminal", path], timeout=45)
    elif shutil.which("ffplay"):
        subprocess.run(["ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet", path], timeout=45)


def synthesize_edge(text: str, voice: str, out_mp3: str) -> bool:
    edge_bin = find_venv_bin("edge-tts")
    if not edge_bin:
        return False
    try:
        subprocess.run(
            [edge_bin, "--voice", voice, "--text", text, "--write-media", out_mp3],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=6,
        )
        return os.path.isfile(out_mp3) and os.path.getsize(out_mp3) > 300
    except Exception:
        return False


def synthesize_gtts(text: str, out_mp3: str) -> bool:
    py_bin = find_venv_bin("python") or sys.executable
    try:
        code = (
            "import sys; from gtts import gTTS; "
            "gTTS(sys.argv[1], lang='ru').save(sys.argv[2])"
        )
        subprocess.run(
            [py_bin, "-c", code, text, out_mp3],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=12,
        )
        return os.path.isfile(out_mp3) and os.path.getsize(out_mp3) > 300
    except Exception:
        return False


def main():
    if len(sys.argv) < 2:
        return
    text = clean_for_speech(sys.argv[1])
    voice = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] else "ru-RU-DmitryNeural"
    if not text:
        return

    # Stop any currently playing companion TTS utterance
    subprocess.run(["pkill", "-f", "qs-companion-tts.mp3"], stderr=subprocess.DEVNULL)

    out_mp3 = os.path.join(tempfile.gettempdir(), "qs-companion-tts.mp3")
    try:
        ok = synthesize_edge(text, voice, out_mp3)
        if not ok:
            ok = synthesize_gtts(text, out_mp3)
        if ok:
            play_audio(out_mp3)
    finally:
        try:
            if os.path.exists(out_mp3):
                os.remove(out_mp3)
        except Exception:
            pass


if __name__ == "__main__":
    main()
