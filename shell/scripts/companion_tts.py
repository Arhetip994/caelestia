#!/usr/bin/env python3
"""
Natural Russian/English TTS speaker for Antigravity Companion.
Uses edge-tts (Microsoft Edge Neural voices: ru-RU-DmitryNeural / ru-RU-SvetlanaNeural)
and plays via mpv/ffplay. Cancels any prior utterance so speech never overlaps.
"""

import os
import re
import shutil
import subprocess
import sys
import tempfile


def clean_for_speech(text: str) -> str:
    s = (text or "").strip()
    # Strip markdown code blocks, links, tags, and emojis
    s = re.sub(r"```[\s\S]*?```", " код ", s)
    s = re.sub(r"`([^`]+)`", r"\1", s)
    s = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", s)
    s = re.sub(r"\[(ACTION|CMD):[^\]]+\]", "", s, flags=re.I)
    s = re.sub(r"[*_~#>]", "", s)
    s = re.sub(r"https?://\S+", "ссылка", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s[:450]


def find_edge_tts_bin() -> str:
    for c in (
        os.path.expanduser("~/.local/share/caelestia-tts/bin/edge-tts"),
        os.path.expanduser("~/.local/bin/edge-tts"),
        shutil.which("edge-tts") or "",
    ):
        if c and os.path.isfile(c) and os.access(c, os.X_OK):
            return c
    return ""


def play_audio(path: str) -> None:
    if shutil.which("mpv"):
        subprocess.run(["mpv", "--no-video", "--really-quiet", "--no-terminal", path], timeout=45)
    elif shutil.which("ffplay"):
        subprocess.run(["ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet", path], timeout=45)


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
    edge_bin = find_edge_tts_bin()
    if edge_bin:
        try:
            subprocess.run(
                [edge_bin, "--voice", voice, "--text", text, "--write-media", out_mp3],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=20,
            )
            if os.path.isfile(out_mp3) and os.path.getsize(out_mp3) > 200:
                play_audio(out_mp3)
        except Exception:
            pass
        finally:
            try:
                if os.path.exists(out_mp3):
                    os.remove(out_mp3)
            except Exception:
                pass


if __name__ == "__main__":
    main()
