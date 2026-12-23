#!/usr/bin/env python3
"""
Streaming + Vision + Connection-Test AI backend for Caelestia Companion.
Supports Google Gemini, OpenAI Chat Completions (/v1/chat/completions),
OpenAI Responses API (/v1/responses), and OpenRouter using Python stdlib only.
"""

import base64
import json
import mimetypes
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request


def emit(obj: dict) -> None:
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def encode_image(path: str):
    if not path or not os.path.isfile(path):
        return None, None
    mime, _ = mimetypes.guess_type(path)
    if not mime:
        mime = "image/jpeg" if path.lower().endswith((".jpg", ".jpeg")) else "image/png"
    with open(path, "rb") as f:
        b64 = base64.b64encode(f.read()).decode("ascii")
    return mime, b64


def normalize_openai_url(provider: str, endpoint: str, force_responses: bool = False) -> str:
    default_url = (
        "https://openrouter.ai/api/v1/chat/completions"
        if provider == "openrouter"
        else "https://api.openai.com/v1/chat/completions"
    )
    url = (endpoint or "").strip().rstrip("/")
    if not url:
        return default_url
    if force_responses:
        if url.endswith("/chat/completions"):
            return url[:-len("/chat/completions")] + "/responses"
        if url.endswith("/responses"):
            return url
        if url.endswith("/v1"):
            return url + "/responses"
        return url + "/v1/responses"
    if url.endswith("/chat/completions") or url.endswith("/responses"):
        return url
    if url.endswith("/v1"):
        return url + "/chat/completions"
    return url + "/v1/chat/completions"


def build_headers(provider: str, api_key: str) -> dict:
    headers = {
        "Content-Type": "application/json",
        "Authorization": f"Bearer {api_key}",
        "User-Agent": "CaelestiaCompanion/1.0",
    }
    if provider == "openrouter":
        headers["HTTP-Referer"] = "https://github.com/Arhetip994/caelestia"
        headers["X-Title"] = "Caelestia Companion"
    return headers


def stream_gemini(model: str, api_key: str, endpoint: str, system_prompt: str, history: list, prompt: str, img_mime, img_b64):
    url = endpoint or f"https://generativelanguage.googleapis.com/v1beta/models/{model}:streamGenerateContent?alt=sse&key={api_key}"

    contents = []
    for h in history:
        txt = (h.get("text") or "").strip()
        if not txt:
            continue
        contents.append({
            "role": "user" if h.get("role") == "user" else "model",
            "parts": [{"text": txt}],
        })

    user_parts = [{"text": prompt}]
    if img_mime and img_b64:
        user_parts.append({"inline_data": {"mime_type": img_mime, "data": img_b64}})
    contents.append({"role": "user", "parts": user_parts})

    payload = {
        "system_instruction": {"parts": [{"text": system_prompt}]},
        "contents": contents,
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=45) as resp:
        for raw_line in resp:
            line = raw_line.decode("utf-8", errors="ignore").strip()
            if not line.startswith("data:"):
                continue
            data_str = line[5:].strip()
            if not data_str or data_str == "[DONE]":
                continue
            try:
                chunk = json.loads(data_str)
            except json.JSONDecodeError:
                continue
            cands = chunk.get("candidates") or []
            if not cands:
                continue
            parts = (cands[0].get("content") or {}).get("parts") or []
            for p in parts:
                delta = p.get("text")
                if delta:
                    emit({"type": "delta", "text": delta})
    emit({"type": "done"})


def stream_openai_responses(provider: str, model: str, api_key: str, endpoint: str, system_prompt: str, history: list, prompt: str, img_mime, img_b64):
    url = normalize_openai_url(provider, endpoint, force_responses=True)
    input_items = []
    for h in history:
        txt = (h.get("text") or "").strip()
        if not txt:
            continue
        role = "user" if h.get("role") == "user" else "assistant"
        part_type = "input_text" if role == "user" else "output_text"
        input_items.append({"role": role, "content": [{"type": part_type, "text": txt}]})

    user_content = [{"type": "input_text", "text": prompt}]
    if img_mime and img_b64:
        user_content.append({"type": "input_image", "image_url": f"data:{img_mime};base64,{img_b64}"})
    input_items.append({"role": "user", "content": user_content})

    payload = {
        "model": model,
        "instructions": system_prompt,
        "input": input_items,
        "stream": True,
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers=build_headers(provider, api_key),
    )
    emitted_any = False
    with urllib.request.urlopen(req, timeout=50) as resp:
        for raw_line in resp:
            line = raw_line.decode("utf-8", errors="ignore").strip()
            if not line.startswith("data:"):
                continue
            data_str = line[5:].strip()
            if not data_str or data_str == "[DONE]":
                continue
            try:
                chunk = json.loads(data_str)
            except json.JSONDecodeError:
                continue
            ctype = chunk.get("type") or ""
            if ctype == "response.output_text.delta":
                delta = chunk.get("delta")
                if delta:
                    emitted_any = True
                    emit({"type": "delta", "text": delta})
            elif ctype == "response.output_text.done" and not emitted_any:
                txt = chunk.get("text")
                if txt:
                    emitted_any = True
                    emit({"type": "delta", "text": txt})
    emit({"type": "done"})


def stream_openai_compat(provider: str, model: str, api_key: str, endpoint: str, system_prompt: str, history: list, prompt: str, img_mime, img_b64):
    url = normalize_openai_url(provider, endpoint, force_responses=False)
    if url.endswith("/responses"):
        stream_openai_responses(provider, model, api_key, url, system_prompt, history, prompt, img_mime, img_b64)
        return

    messages = [{"role": "system", "content": system_prompt}]
    for h in history:
        txt = (h.get("text") or "").strip()
        if not txt:
            continue
        messages.append({
            "role": "user" if h.get("role") == "user" else "assistant",
            "content": txt,
        })

    if img_mime and img_b64:
        messages.append({
            "role": "user",
            "content": [
                {"type": "text", "text": prompt},
                {"type": "image_url", "image_url": {"url": f"data:{img_mime};base64,{img_b64}"}},
            ],
        })
    else:
        messages.append({"role": "user", "content": prompt})

    payload = {
        "model": model,
        "messages": messages,
        "stream": True,
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers=build_headers(provider, api_key),
    )
    try:
        with urllib.request.urlopen(req, timeout=45) as resp:
            for raw_line in resp:
                line = raw_line.decode("utf-8", errors="ignore").strip()
                if not line.startswith("data:"):
                    continue
                data_str = line[5:].strip()
                if not data_str or data_str == "[DONE]":
                    continue
                try:
                    chunk = json.loads(data_str)
                except json.JSONDecodeError:
                    continue
                choices = chunk.get("choices") or []
                if not choices:
                    continue
                delta = (choices[0].get("delta") or {}).get("content")
                if delta:
                    emit({"type": "delta", "text": delta})
        emit({"type": "done"})
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="ignore")
        if e.code in (400, 404, 405) and "/responses" in body:
            # Auto-fallback to OpenAI Responses API
            stream_openai_responses(provider, model, api_key, endpoint, system_prompt, history, prompt, img_mime, img_b64)
            return
        raise urllib.error.HTTPError(e.url, e.code, e.msg, e.hdrs, None) from Exception(body)


def extract_responses_text(data: dict) -> str:
    if isinstance(data.get("output_text"), str) and data["output_text"].strip():
        return data["output_text"].strip()
    for item in (data.get("output") or []):
        for part in (item.get("content") or []):
            if isinstance(part.get("text"), str) and part["text"].strip():
                return part["text"].strip()
    return "OK"


def test_openai_responses(provider: str, model: str, api_key: str, endpoint: str, t0: float):
    url = normalize_openai_url(provider, endpoint, force_responses=True)
    payload = {
        "model": model,
        "input": "Reply with one word: OK",
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers=build_headers(provider, api_key),
    )
    with urllib.request.urlopen(req, timeout=20) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    reply = extract_responses_text(data)
    ms = int((time.monotonic() - t0) * 1000)
    emit({"type": "test", "ok": True, "ms": ms, "reply": reply[:40]})


def find_opencode_bin() -> str:
    candidates = [
        os.path.expanduser("~/.opencode/bin/opencode"),
        shutil.which("opencode") or "",
    ]
    for c in candidates:
        if c and os.path.isfile(c) and os.access(c, os.X_OK):
            return c
    return ""


def stream_opencode(model: str, system_prompt: str, prompt: str, img_path: str, session_id: str, auto_approve: bool, workdir: str):
    oc_bin = find_opencode_bin()
    if not oc_bin:
        emit({"type": "error", "text": "OpenCode CLI не найден (~/.opencode/bin/opencode)."})
        return

    cmd = [oc_bin, "run", "--format", "json"]
    if model:
        cmd += ["-m", model]
    if session_id:
        cmd += ["-s", session_id]
    if auto_approve:
        cmd += ["--auto"]
    if img_path and os.path.isfile(img_path):
        cmd += ["-f", img_path]

    # Prepend compact persona/action hint only on the first turn of a session
    full_prompt = prompt
    if not session_id and system_prompt:
        full_prompt = f"[Системная инструкция: {system_prompt}]\n\nЗапрос пользователя: {prompt}"
    cmd.append(full_prompt)

    cwd = os.path.expanduser(workdir) if workdir else os.path.expanduser("~")
    if not os.path.isdir(cwd):
        cwd = os.path.expanduser("~")

    proc = subprocess.Popen(
        cmd,
        cwd=cwd,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        bufsize=1,
    )
    got_session = session_id
    emitted_text = False
    last_error = ""
    try:
        for raw_line in proc.stdout:
            line = raw_line.strip()
            if not line or not line.startswith("{"):
                continue
            try:
                evt = json.loads(line)
            except json.JSONDecodeError:
                continue
            sid = evt.get("sessionID")
            if sid and sid != got_session:
                got_session = sid
                emit({"type": "session", "sessionId": sid})
            etype = evt.get("type") or ""
            if etype == "text":
                txt = (evt.get("part") or {}).get("text") or ""
                if txt:
                    emitted_text = True
                    emit({"type": "delta", "text": txt})
            elif etype == "tool_use":
                part = evt.get("part") or {}
                tname = part.get("tool") or part.get("name") or "tool"
                emit({"type": "status", "text": f"⚙️ {tname}..."})
            elif etype in ("error", "retry"):
                err = evt.get("error") or {}
                msg = err.get("message") or str(err)
                if msg:
                    last_error = msg[:200]
                if etype == "retry" and (evt.get("attempt") or 0) >= 2:
                    proc.terminate()
                    emit({"type": "error", "text": f"OpenCode ошибка: {last_error}"})
                    return
        proc.wait(timeout=10)
    except Exception as e:
        proc.kill()
        emit({"type": "error", "text": f"Ошибка OpenCode: {e}"})
        return

    if not emitted_text and last_error:
        emit({"type": "error", "text": f"OpenCode ошибка: {last_error}"})
        return
    emit({"type": "done"})


def test_opencode(model: str, t0: float):
    oc_bin = find_opencode_bin()
    if not oc_bin:
        emit({"type": "test", "ok": False, "ms": 0, "error": "OpenCode CLI не найден (~/.opencode/bin/opencode)"})
        return
    cmd = [oc_bin, "run", "--format", "json", "--archived"]
    if model:
        cmd += ["-m", model]
    cmd.append("Ответь одним словом: OK")
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=25)
        reply = ""
        err_msg = ""
        for line in p.stdout.splitlines():
            line = line.strip()
            if not line.startswith("{"):
                continue
            try:
                evt = json.loads(line)
            except json.JSONDecodeError:
                continue
            if evt.get("type") == "text":
                reply += (evt.get("part") or {}).get("text") or ""
            elif evt.get("type") in ("error", "retry"):
                err_msg = (evt.get("error") or {}).get("message") or str(evt.get("error") or "")
        ms = int((time.monotonic() - t0) * 1000)
        if reply.strip():
            emit({"type": "test", "ok": True, "ms": ms, "reply": reply.strip()[:40]})
        else:
            emit({"type": "test", "ok": False, "ms": ms, "error": (err_msg or p.stderr.strip() or "Пустой ответ от OpenCode")[:160]})
    except subprocess.TimeoutExpired:
        ms = int((time.monotonic() - t0) * 1000)
        emit({"type": "test", "ok": False, "ms": ms, "error": "Таймаут ответа OpenCode (возможно провайдер недоступен)"})
    except Exception as e:
        ms = int((time.monotonic() - t0) * 1000)
        emit({"type": "test", "ok": False, "ms": ms, "error": str(e)[:140]})


def run_test(provider: str, model: str, api_key: str, endpoint: str):
    t0 = time.monotonic()
    if provider == "opencode":
        test_opencode(model, t0)
        return
    if not api_key:
        emit({"type": "test", "ok": False, "ms": 0, "error": "Не указан API-ключ"})
        return
    try:
        if provider == "gemini":
            url = endpoint or f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}"
            payload = {"contents": [{"parts": [{"text": "Reply with one word: OK"}]}]}
            req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), headers={"Content-Type": "application/json"})
            with urllib.request.urlopen(req, timeout=20) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            reply = data["candidates"][0]["content"]["parts"][0]["text"].strip()
            ms = int((time.monotonic() - t0) * 1000)
            emit({"type": "test", "ok": True, "ms": ms, "reply": reply[:40]})
            return

        url = normalize_openai_url(provider, endpoint, force_responses=False)
        if url.endswith("/responses"):
            test_openai_responses(provider, model, api_key, url, t0)
            return

        payload = {"model": model, "messages": [{"role": "user", "content": "Reply with one word: OK"}], "max_tokens": 12}
        req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), headers=build_headers(provider, api_key))
        try:
            with urllib.request.urlopen(req, timeout=20) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            reply = data["choices"][0]["message"]["content"].strip()
            ms = int((time.monotonic() - t0) * 1000)
            emit({"type": "test", "ok": True, "ms": ms, "reply": reply[:40]})
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf-8", errors="ignore")
            if e.code in (400, 404, 405) and "/responses" in body:
                test_openai_responses(provider, model, api_key, endpoint, t0)
                return
            ms = int((time.monotonic() - t0) * 1000)
            msg = f"HTTP {e.code}"
            try:
                j = json.loads(body)
                err_msg = (j.get("error") or {}).get("message")
                if err_msg:
                    msg = f"HTTP {e.code}: {err_msg[:140]}"
            except Exception:
                if body:
                    msg = f"HTTP {e.code}: {body[:120]}"
            emit({"type": "test", "ok": False, "ms": ms, "error": msg})
    except urllib.error.HTTPError as e:
        ms = int((time.monotonic() - t0) * 1000)
        body = e.read().decode("utf-8", errors="ignore")
        msg = f"HTTP {e.code}: {body[:140]}" if body else f"HTTP {e.code}"
        emit({"type": "test", "ok": False, "ms": ms, "error": msg})
    except Exception as e:
        ms = int((time.monotonic() - t0) * 1000)
        emit({"type": "test", "ok": False, "ms": ms, "error": str(e)[:140]})


def main():
    try:
        raw = sys.stdin.read()
        cfg = json.loads(raw) if raw.strip() else {}
    except Exception as e:
        emit({"type": "error", "text": f"Неверный запрос: {e}"})
        return

    mode = cfg.get("mode", "chat")
    provider = (cfg.get("provider") or "gemini").strip().lower()
    model = (cfg.get("model") or "gemini-2.5-flash").strip()
    api_key = (cfg.get("apiKey") or "").strip()
    endpoint = (cfg.get("endpoint") or "").strip()

    if mode == "test":
        run_test(provider, model, api_key, endpoint)
        return

    system_prompt = (cfg.get("systemPrompt") or "").strip()
    history = cfg.get("history") or []
    prompt = (cfg.get("prompt") or "").strip()
    image_path = (cfg.get("imagePath") or "").strip()
    file_path = (cfg.get("filePath") or "").strip()

    if provider == "opencode":
        stream_opencode(
            model=model,
            system_prompt=system_prompt,
            prompt=prompt,
            img_path=image_path or file_path,
            session_id=(cfg.get("sessionId") or "").strip(),
            auto_approve=bool(cfg.get("autoApprove", True)),
            workdir=(cfg.get("workdir") or "").strip(),
        )
        return

    if not api_key:
        emit({"type": "error", "text": "API-ключ не указан. Добавь его в Nexus → Компаньон и ИИ."})
        return

    if file_path and os.path.isfile(file_path):
        try:
            with open(file_path, "r", encoding="utf-8", errors="replace") as f:
                content = f.read(12000)
            fname = os.path.basename(file_path)
            prompt = f"{prompt}\n\n--- Файл: {fname} ---\n{content}"
        except Exception as e:
            prompt = f"{prompt}\n\n(Не удалось прочитать файл {file_path}: {e})"

    img_mime, img_b64 = encode_image(image_path)

    try:
        if provider == "gemini":
            stream_gemini(model, api_key, endpoint, system_prompt, history, prompt, img_mime, img_b64)
        else:
            stream_openai_compat(provider, model, api_key, endpoint, system_prompt, history, prompt, img_mime, img_b64)
    except urllib.error.HTTPError as e:
        body = ""
        try:
            body = e.read().decode("utf-8", errors="ignore")
        except Exception:
            if e.__cause__:
                body = str(e.__cause__)
        msg = f"Ошибка API ({e.code})"
        try:
            j = json.loads(body)
            err_msg = (j.get("error") or {}).get("message")
            if err_msg:
                msg = f"Ошибка API ({e.code}): {err_msg[:180]}"
        except Exception:
            if body:
                msg = f"Ошибка API ({e.code}): {body[:160]}"
        emit({"type": "error", "text": msg})
    except Exception as e:
        emit({"type": "error", "text": f"Ошибка сети: {e}"})


if __name__ == "__main__":
    main()
