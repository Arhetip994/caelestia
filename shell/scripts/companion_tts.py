#!/usr/bin/env python3
"""
Natural offline neural Russian TTS speaker for Antigravity Companion.
1. Primary: Piper TTS (ONNX neural voices: ru_RU-dmitri-medium / ru_RU-irina-medium)
   -> 100% offline, ~0.2s latency, direct WAV to PipeWire (pw-play), natural cadence.
2. Fallback: gTTS (if Piper voice model is missing).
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


def play_wav(wav_path: str) -> None:
    if shutil.which("pw-play"):
        subprocess.run(["pw-play", wav_path], timeout=45)
    elif shutil.which("mpv"):
        subprocess.run(["mpv", "--no-video", "--really-quiet", "--no-terminal", wav_path], timeout=45)
    elif shutil.which("ffplay"):
        subprocess.run(["ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet", wav_path], timeout=45)


def synthesize_piper(text: str, voice: str, out_wav: str) -> bool:
    piper_bin = find_venv_bin("piper")
    if not piper_bin:
        return False
    voices_dir = os.path.expanduser("~/.local/share/piper-voices")
    want_female = "svetlana" in voice.lower() or "irina" in voice.lower()
    model_name = "ru_RU-irina-medium.onnx" if want_female else "ru_RU-dmitri-medium.onnx"
    model_path = os.path.join(voices_dir, model_name)
    if not os.path.isfile(model_path):
        # Fallback to whichever model exists
        for alt in ("ru_RU-irina-medium.onnx", "ru_RU-dmitri-medium.onnx"):
            cand = os.path.join(voices_dir, alt)
            if os.path.isfile(cand):
                model_path = cand
                break
        else:
            return False
    try:
        subprocess.run(
            [
                piper_bin,
                "--model", model_path,
                "--output_file", out_wav,
                "--length_scale", "0.94",
                "--sentence_silence", "0.18",
            ],
            input=text,
            text=True,
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=15,
        )
        return os.path.isfile(out_wav) and os.path.getsize(out_wav) > 400
    except Exception:
        return False


def synthesize_gtts_wav(text: str, out_wav: str) -> bool:
    py_bin = find_venv_bin("python") or sys.executable
    out_mp3 = out_wav + ".mp3"
    try:
        code = "import sys; from gtts import gTTS; gTTS(sys.argv[1], lang='ru').save(sys.argv[2])"
        subprocess.run(
            [py_bin, "-c", code, text, out_mp3],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=10,
        )
        if shutil.which("ffmpeg"):
            subprocess.run(
                ["ffmpeg", "-y", "-loglevel", "error", "-i", out_mp3, out_wav],
                check=True,
                timeout=10,
            )
            return os.path.isfile(out_wav) and os.path.getsize(out_wav) > 400
    except Exception:
        pass
    finally:
        try:
            if os.path.exists(out_mp3):
                os.remove(out_mp3)
        except Exception:
            pass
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

    out_wav = os.path.join(tempfile.gettempdir(), "qs-companion-tts.wav")
    try:
        ok = synthesize_piper(text, voice, out_wav)
        if not ok:
            ok = synthesize_gtts_wav(text, out_wav)
        if ok:
            play_wav(out_wav)
    finally:
        try:
            if os.path.exists(out_wav):
                os.remove(out_wav)
        except Exception:
            pass


if __name__ == "__main__":
    main()
