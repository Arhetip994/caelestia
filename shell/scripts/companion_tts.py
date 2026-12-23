#!/usr/bin/env python3
"""
Fast, reliable Russian/English TTS speaker for Antigravity Companion.
Uses gTTS (instant ~0.5s HTTPS synthesis, zero WebSocket 1006 hangs) with optional
edge-tts fallback, playing natively through PipeWire (pw-play) or mpv.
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


def play_audio(mp3_path: str) -> None:
    wav_path = mp3_path + ".wav"
    if shutil.which("pw-play") and shutil.which("ffmpeg"):
        try:
            subprocess.run(
                ["ffmpeg", "-y", "-loglevel", "error", "-i", mp3_path, wav_path],
                check=True,
                timeout=10,
            )
            subprocess.run(["pw-play", wav_path], timeout=45)
            return
        except Exception:
            pass
        finally:
            try:
                if os.path.exists(wav_path):
                    os.remove(wav_path)
            except Exception:
                pass
    if shutil.which("mpv"):
        subprocess.run(["mpv", "--no-video", "--really-quiet", "--no-terminal", mp3_path], timeout=45)
    elif shutil.which("ffplay"):
        subprocess.run(["ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet", mp3_path], timeout=45)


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
            timeout=10,
        )
        return os.path.isfile(out_mp3) and os.path.getsize(out_mp3) > 300
    except Exception:
        return False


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
            timeout=5,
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

    # Stop any previous utterance so speech never overlaps
    subprocess.run(["pkill", "-f", "qs-companion-tts"], stderr=subprocess.DEVNULL)

    out_mp3 = os.path.join(tempfile.gettempdir(), "qs-companion-tts.mp3")
    try:
        # gTTS first: instant (~0.5s) and reliable without Microsoft 1006 WebSocket drops
        ok = synthesize_gtts(text, out_mp3)
        if not ok:
            ok = synthesize_edge(text, voice, out_mp3)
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
