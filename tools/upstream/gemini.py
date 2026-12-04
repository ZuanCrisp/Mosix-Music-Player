"""Google Gemini client with key and model fallback.

Keys come from GEMINI_API_KEY_1 ... GEMINI_API_KEY_10 (and GEMINI_API_KEY).
Models come from GEMINI_MODELS (comma separated, best first) or, when that is
empty, from the models the first working key can use: Pro, then Flash, then
Flash-Lite, newest version first within each tier.

A request tries the current model with every key that still has quota, then
the next model. A key that hits a quota limit on a model is skipped for that
model for the rest of the run. When every model and key is used up,
``generate`` returns None and the caller falls back to the rule-based path.
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

API = "https://generativelanguage.googleapis.com/v1beta"
_SKIP_WORDS = (
    "embedding", "tts", "image", "audio", "live", "vision", "robotics",
    "computer-use", "native", "latest", "learnlm", "aqa", "gemma", "nano",
)
_TIER = {"pro": 0, "flash": 1, "flash-lite": 2}


def _log(msg):
    print(f"[gemini] {msg}", file=sys.stderr, flush=True)


def _keys():
    keys = []
    for i in range(1, 11):
        value = os.environ.get(f"GEMINI_API_KEY_{i}", "").strip()
        if value:
            keys.append(value)
    single = os.environ.get("GEMINI_API_KEY", "").strip()
    if single and single not in keys:
        keys.append(single)
    return keys


def _request(url, key, body=None, timeout=300):
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(
        url,
        data=data,
        method="POST" if body is not None else "GET",
        headers={"Content-Type": "application/json", "x-goog-api-key": key},
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def _rank(name):
    """Sort key for a model id such as gemini-2.5-flash-lite."""
    short = name.split("/")[-1]
    m = re.match(r"gemini-(\d+(?:\.\d+)?)-(pro|flash-lite|flash)(.*)$", short)
    if not m:
        return None
    version = float(m.group(1))
    tier = _TIER[m.group(2)]
    rest = m.group(3)
    preview = 1 if ("preview" in rest or "exp" in rest) else 0
    return (tier, -version, preview, len(rest), short)


class Gemini:
    def __init__(self, max_models=6):
        self.keys = _keys()
        self.max_models = max_models
        self.exhausted = set()  # (model, key index)
        self.dead_models = set()
        self.models = []
        self.calls = 0
        self.usage = {}  # model -> successful calls
        self.events = []
        if self.keys:
            self.models = self._pick_models()
        _log(f"{len(self.keys)} key(s), models: {', '.join(self.models) or 'none'}")

    @property
    def available(self):
        if not self.keys or not self.models:
            return False
        for model in self.models:
            if model in self.dead_models:
                continue
            for k in range(len(self.keys)):
                if (model, k) not in self.exhausted:
                    return True
        return False

    def _pick_models(self):
        configured = [m.strip() for m in os.environ.get("GEMINI_MODELS", "").split(",") if m.strip()]
        if configured:
            return configured
        for key in self.keys:
            try:
                names, token = [], ""
                while True:
                    url = f"{API}/models?pageSize=1000" + (f"&pageToken={token}" if token else "")
                    data = _request(url, key, timeout=60)
                    for model in data.get("models", []):
                        if "generateContent" in model.get("supportedGenerationMethods", []):
                            names.append(model["name"].split("/")[-1])
                    token = data.get("nextPageToken", "")
                    if not token:
                        break
            except Exception as exc:  # try the next key
                _log(f"listing models failed: {exc}")
                continue
            ranked = []
            for name in set(names):
                if any(word in name for word in _SKIP_WORDS):
                    continue
                rank = _rank(name)
                if rank:
                    ranked.append((rank, name))
            ranked.sort()
            chosen, per_tier = [], {}
            for rank, name in ranked:
                tier = rank[0]
                if per_tier.get(tier, 0) >= 2:
                    continue
                per_tier[tier] = per_tier.get(tier, 0) + 1
                chosen.append(name)
            return chosen[: self.max_models]
        return []

    def generate(self, prompt, system=None, max_output_tokens=32768):
        """Return (text, model) or (None, None) when nothing could answer."""
        body = {
            "contents": [{"role": "user", "parts": [{"text": prompt}]}],
            "generationConfig": {"temperature": 0.1, "maxOutputTokens": max_output_tokens},
        }
        if system:
            body["systemInstruction"] = {"parts": [{"text": system}]}
        for model in self.models:
            if model in self.dead_models:
                continue
            for k, key in enumerate(self.keys):
                if (model, k) in self.exhausted:
                    continue
                result = self._try(model, k, key, body)
                if result == "dead":
                    break
                if result == "skip":
                    continue
                if result == "bad-request":
                    return None, None
                if result is not None:
                    return result, model
        return None, None

    def _try(self, model, k, key, body):
        url = f"{API}/models/{model}:generateContent"
        for attempt in range(3):
            self.calls += 1
            try:
                data = _request(url, key, body)
            except urllib.error.HTTPError as exc:
                detail = exc.read().decode("utf-8", "replace")[:2000]
                if exc.code == 429:
                    delay = _retry_delay(detail)
                    if delay is not None and delay <= 65 and attempt < 2:
                        _log(f"{model} key {k + 1}: rate limited, waiting {delay:.0f}s")
                        time.sleep(delay + 1)
                        continue
                    _log(f"{model} key {k + 1}: quota used up")
                    self.events.append(f"{model} key {k + 1}: quota used up")
                    self.exhausted.add((model, k))
                    return "skip"
                if exc.code in (401, 403):
                    _log(f"key {k + 1} refused ({exc.code})")
                    self.events.append(f"key {k + 1} refused ({exc.code})")
                    for m in self.models:
                        self.exhausted.add((m, k))
                    return "skip"
                if exc.code == 404:
                    _log(f"{model} not available")
                    self.dead_models.add(model)
                    return "dead"
                if exc.code == 400:
                    _log(f"{model}: bad request: {detail[:300]}")
                    return "bad-request"
                _log(f"{model} key {k + 1}: HTTP {exc.code}, retrying")
                time.sleep(5 * (attempt + 1))
                continue
            except Exception as exc:  # network trouble or timeout
                _log(f"{model} key {k + 1}: {exc}, retrying")
                time.sleep(5 * (attempt + 1))
                continue
            text = _text(data)
            if text is None:
                reason = (data.get("candidates") or [{}])[0].get("finishReason", "no answer")
                _log(f"{model} key {k + 1}: empty answer ({reason})")
                return "skip"
            self.usage[model] = self.usage.get(model, 0) + 1
            return text
        self.exhausted.add((model, k))
        return "skip"

    def summary(self):
        return {
            "keys": len(self.keys),
            "models": self.models,
            "calls": self.calls,
            "answers_by_model": self.usage,
            "events": self.events[-50:],
        }


def _text(data):
    try:
        parts = data["candidates"][0]["content"]["parts"]
    except (KeyError, IndexError, TypeError):
        return None
    text = "".join(p.get("text", "") for p in parts if not p.get("thought"))
    return text or None


def _retry_delay(detail):
    m = re.search(r'"retryDelay":\s*"(\d+(?:\.\d+)?)s"', detail)
    if m:
        return float(m.group(1))
    if "PerMinute" in detail or "per minute" in detail.lower():
        return 60.0
    return None
