#!/usr/bin/env python3
"""
Fast speech-to-text helper for Caelestia Companion Push-to-Talk.
Priority:
  1. Local whisper-cli (whisper-cpp) with ~/.local/share/whisper/ggml-*.bin (offline, ~0.4s, great RU/EN)
  2. Cloud Whisper API (/v1/audio/transcriptions) if whisperApiKey is passed
"""

import glob
import json
import os
import shutil
import subprocess
import sys
import uuid
import urllib.error
import urllib.request


def emit(obj: dict) -> None:
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def find_whisper_model() -> str:
    search_dirs = [
        os.path.expanduser("~/.local/share/whisper"),
        os.path.expanduser("~/.cache/whisper"),
        "/usr/share/whisper.cpp",
        "/usr/share/whisper",
    ]
    preferred = ["ggml-small.bin", "ggml-base.bin", "ggml-medium.bin", "ggml-tiny.bin"]
    for d in search_dirs:
        if not os.path.isdir(d):
            continue
        for name in preferred:
            p = os.path.join(d, name)
            if os.path.isfile(p):
                return p
        any_bin = sorted(glob.glob(os.path.join(d, "*.bin")))
        if any_bin:
            return any_bin[0]
    return ""


def transcribe_whisper_cpp(wav_16k: str, lang: str) -> tuple[bool, str]:
    wbin = shutil.which("whisper-cli") or shutil.which("whisper-cpp") or shutil.which("main")
    if not wbin:
        return False, ""
    model = find_whisper_model()
    if not model:
        return False, "NO_MODEL"
    lang_short = lang.split("-")[0].lower() if lang else "ru"
    cmd = [wbin, "-m", model, "-f", wav_16k, "-l", lang_short, "-nt", "-np", "-nth", "0.6", "-t", "6"]
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
    text = " ".join(line.strip() for line in p.stdout.splitlines() if line.strip()).strip()
    low = text.lower()
    # Filter common Russian/English Whisper hallucination artifacts on pure silence
    hallucinations = (
        "[blank_audio]", "(музыка)", "[музыка]", "субтитры", "редактор субтитров",
        "корректор а.", "продолжение следует", "спасибо за просмотр", "подписывайтесь на канал"
    )
    if not text or any(h in low for h in hallucinations):
        return True, ""
    return True, text


def transcribe_cloud_whisper(wav_16k: str, lang: str, api_key: str, endpoint: str) -> tuple[bool, str]:
    url = (endpoint or "https://api.openai.com/v1/audio/transcriptions").strip()
    boundary = "----CaelestiaVoice" + uuid.uuid4().hex
    lang_short = lang.split("-")[0].lower() if lang else "ru"

    with open(wav_16k, "rb") as f:
        wav_bytes = f.read()

    parts = []
    for name, val in (("model", "whisper-1"), ("language", lang_short)):
        parts.append(
            f"--{boundary}\r\nContent-Disposition: form-data; name=\"{name}\"\r\n\r\n{val}\r\n".encode("utf-8")
        )
    parts.append(
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"voice.wav\"\r\nContent-Type: audio/wav\r\n\r\n".encode("utf-8")
        + wav_bytes
        + b"\r\n"
    )
    parts.append(f"--{boundary}--\r\n".encode("utf-8"))
    body = b"".join(parts)

    req = urllib.request.Request(
        url,
        data=body,
        headers={
            "Content-Type": f"multipart/form-data; boundary={boundary}",
            "Authorization": f"Bearer {api_key}",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=25) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    return True, (data.get("text") or "").strip()


def main():
    if len(sys.argv) < 2:
        emit({"ok": False, "error": "Не передан аудиофайл"})
        return

    raw_wav = sys.argv[1]
    lang = sys.argv[2] if len(sys.argv) > 2 else "ru-RU"
    api_key = sys.argv[3] if len(sys.argv) > 3 else ""
    endpoint = sys.argv[4] if len(sys.argv) > 4 else ""
    wav_16k = raw_wav + ".16k.wav"

    if not os.path.isfile(raw_wav) or os.path.getsize(raw_wav) < 1200:
        emit({"ok": False, "error": "Запись слишком короткая — удерживай чуть дольше"})
        return

    try:
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", raw_wav, "-ac", "1", "-ar", "16000", "-c:a", "pcm_s16le", wav_16k],
            check=True,
            timeout=15,
        )

        # 1. Local whisper-cpp (fastest, 100% offline)
        ok, res = transcribe_whisper_cpp(wav_16k, lang)
        if ok:
            if res:
                emit({"ok": True, "text": res})
            else:
                emit({"ok": False, "error": "Речь не распознана — попробуй чуть громче"})
            return

        # 2. Cloud Whisper API if key provided
        if api_key.strip():
            _, txt = transcribe_cloud_whisper(wav_16k, lang, api_key.strip(), endpoint)
            if txt:
                emit({"ok": True, "text": txt})
            else:
                emit({"ok": False, "error": "Пустой ответ распознавания"})
            return

        if res == "NO_MODEL":
            emit({"ok": False, "error": "Нет модели Whisper: скачай ggml-base.bin в ~/.local/share/whisper/"})
        else:
            emit({"ok": False, "error": "Установи whisper-cpp (sudo pacman -S whisper-cpp) и модель ggml-base.bin в ~/.local/share/whisper/"})
    except urllib.error.HTTPError as e:
        emit({"ok": False, "error": f"Ошибка Whisper API (HTTP {e.code})"})
    except Exception as e:
        emit({"ok": False, "error": f"Ошибка STT: {e}"})
    finally:
        for p in (raw_wav, wav_16k):
            try:
                if os.path.exists(p):
                    os.remove(p)
            except Exception:
                pass


if __name__ == "__main__":
    main()
