#!/usr/bin/env python3
"""Google Gemini client for Upstream Sync: model chain, key rotation, cooldowns.

The models and the order normal and complex work tries them in live in
models.json. Keys come from GEMINI_API_KEY_1 ... GEMINI_API_KEY_10 (and
GEMINI_API_KEY). GEMINI_MODELS (comma separated ids, best first) replaces the
model list for both kinds of work.

Every key has its own quota for every model, so the client keeps one "slot"
per (model, key). A request walks the chain model by model; within a model it
rotates through the keys, starting after the key that answered last. Each
error puts only the slot, the key or the model it concerns out of use, for as
long as that error lasts. When nothing can answer, the caller gets a Result
whose status says why and uses its rule-based fallback.

Check the keys without merging anything:

    python3 gemini.py --check [--ping none|one|all]

README.md ("Sistem fallback AI") describes the behaviour.
"""
import argparse
import json
import os
import random
import re
import signal
import sys
import time
import urllib.error
import urllib.request

API = "https://generativelanguage.googleapis.com/v1beta"
HERE = os.path.dirname(os.path.abspath(__file__))

OK, NEXT_KEY, NEXT_MODEL, STOP, RETRY = "ok", "next-key", "next-model", "stop", "retry"
BLOCK_REASONS = {"SAFETY", "RECITATION", "BLOCKLIST", "PROHIBITED_CONTENT", "SPII",
                 "IMAGE_SAFETY", "LANGUAGE"}
DEFAULT_INPUT_LIMIT = 1_000_000
DEFAULT_OUTPUT_LIMIT = 65_536


def _log(msg):
    print(f"[gemini] {msg}", file=sys.stderr, flush=True)


class Cancelled(KeyboardInterrupt):
    """The workflow run was cancelled. Never caught by the fallback code."""


def install_cancel_handler():
    """Turn SIGTERM (a cancelled GitHub run) into an immediate stop."""
    def handler(signum, frame):
        _log("run cancelled: stopping now, no fallback")
        raise Cancelled()
    signal.signal(signal.SIGTERM, handler)


class Result:
    """What generate() returns. ``status`` is ok, too_large, truncated,
    blocked, bad_request or unavailable."""

    def __init__(self, status, text=None, model=None, lite=False, note=""):
        self.status = status
        self.text = text
        self.model = model
        self.lite = lite
        self.note = note

    def __bool__(self):
        return self.status == OK and bool(self.text)


def _keys():
    keys = []
    for i in range(1, 11):
        value = os.environ.get(f"GEMINI_API_KEY_{i}", "").strip()
        if value:
            keys.append((f"GEMINI_API_KEY_{i}", value))
    single = os.environ.get("GEMINI_API_KEY", "").strip()
    if single and single not in [v for _, v in keys]:
        keys.append(("GEMINI_API_KEY", single))
    return keys


def load_config():
    with open(os.path.join(HERE, "models.json"), encoding="utf-8") as fh:
        cfg = json.load(fh)
    override = [m.strip() for m in os.environ.get("GEMINI_MODELS", "").split(",") if m.strip()]
    if override:
        cfg["models"] = [{"name": m, "id": m, "lite": "lite" in m} for m in override]
        for kind in ("normal", "complex"):
            cfg[kind]["order"] = list(override)
    return cfg


def _request(url, key, body=None, timeout=120):
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(
        url,
        data=data,
        method="POST" if body is not None else "GET",
        headers={"Content-Type": "application/json", "x-goog-api-key": key},
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def _norm(text):
    return re.sub(r"[^a-z0-9]", "", text.lower())


def _match(entry, listed):
    """Pick the listed model id that is this entry: the exact id, then a dated
    or -preview variant of it, then one whose display name matches."""
    want = entry["id"]
    variant = re.compile(re.escape(want) + r"(-preview)?(-\d{2}-\d{2,4}|-\d{3})?")
    best = None
    for mid, info in listed.items():
        display = _norm(info.get("displayName", ""))
        if mid == want:
            score = 0
        elif variant.fullmatch(mid):
            score = 2 if "preview" in mid else 1
        elif display == _norm(entry["name"]):
            score = 3
        elif display == _norm(entry["name"]) + "preview":
            score = 4
        else:
            continue
        cand = (score, len(mid), mid)
        if best is None or cand < best:
            best = cand
    return best[2] if best else None


def _estimate(text):
    """Rough token count for code: about 3.2 characters per token."""
    return int(len(text or "") / 3.2) + 1


def _is_timeout(exc):
    if isinstance(exc, TimeoutError):
        return True
    return isinstance(exc, urllib.error.URLError) and isinstance(exc.reason, TimeoutError)


def _parse_error(exc):
    raw = exc.read().decode("utf-8", "replace")[:4000]
    try:
        err = json.loads(raw).get("error", {})
    except (ValueError, AttributeError):
        err = {"message": raw}
    info = {"code": exc.code, "status": err.get("status", ""), "message": err.get("message", raw),
            "reasons": [], "quotas": [], "quota_value": None, "delay": None}
    for d in err.get("details", []) or []:
        kind = d.get("@type", "")
        if kind.endswith("ErrorInfo"):
            info["reasons"].append(d.get("reason", ""))
        elif kind.endswith("QuotaFailure"):
            for v in d.get("violations", []) or []:
                info["quotas"].append(f"{v.get('quotaId', '')} {v.get('quotaMetric', '')}")
                if v.get("quotaValue") is not None:
                    info["quota_value"] = str(v["quotaValue"])
        elif kind.endswith("RetryInfo"):
            m = re.match(r"(\d+(?:\.\d+)?)s", str(d.get("retryDelay", "")))
            if m:
                info["delay"] = float(m.group(1))
    if info["delay"] is None:
        m = re.search(r"retry in (\d+(?:\.\d+)?)s", info["message"], re.I)
        if m:
            info["delay"] = float(m.group(1))
    return info


def _text(data):
    try:
        parts = data["candidates"][0]["content"]["parts"]
    except (KeyError, IndexError, TypeError):
        return None
    text = "".join(p.get("text", "") for p in parts if not p.get("thought"))
    return text or None


class Gemini:
    def __init__(self, job="sync"):
        self.cfg = load_config()
        self.limits = self.cfg["limits"]
        self.budget = 60 * self.limits.get("budget_minutes", {}).get(job, 45)
        self.started = time.time()
        self.key_entries = _keys()
        self.keys = [v for _, v in self.key_entries]
        self.models = self.cfg["models"]
        self.index = {m["name"]: i for i, m in enumerate(self.models)}
        self.key_dead = {}          # key index -> reason
        self.model_until = {}       # model index -> time it can be used again
        self.no_thinking = set()    # model indexes that refused thinkingConfig
        self.next_key = {}          # model index -> key index to start with
        self.slot = {}
        self.calls = 0
        self.usage = {}
        self.events = []
        self.net_failures = 0
        self.stopped = ""
        for mi in range(len(self.models)):
            for ki in range(len(self.keys)):
                self.slot[(mi, ki)] = {"id": self.models[mi]["id"], "in": DEFAULT_INPUT_LIMIT,
                                       "out": DEFAULT_OUTPUT_LIMIT, "state": "ok", "until": 0.0,
                                       "why": "", "answers": 0, "strikes": 0, "verified": False}
        if self.keys:
            self._discover()
        found = [m["name"] for mi, m in enumerate(self.models) if self._model_alive(mi)]
        _log(f"{len(self.keys)} key(s), models: {', '.join(found) or 'none'}")
        if not self.keys:
            self.stopped = "no API key"

    # ----------------------------------------------------------------- setup

    def _event(self, msg):
        _log(msg)
        self.events.append(msg)

    def _discover(self):
        """List the models each key can use and match them to models.json."""
        for ki, key in enumerate(self.keys):
            name = self.key_entries[ki][0]
            listed, token = {}, ""
            try:
                while True:
                    url = f"{API}/models?pageSize=1000" + (f"&pageToken={token}" if token else "")
                    data = _request(url, key, timeout=60)
                    for model in data.get("models", []):
                        if "generateContent" in model.get("supportedGenerationMethods", []):
                            listed[model["name"].split("/")[-1]] = model
                    token = data.get("nextPageToken", "")
                    if not token:
                        break
            except urllib.error.HTTPError as exc:
                err = _parse_error(exc)
                if exc.code in (400, 401, 403):
                    self._kill_key(ki, f"refused by Google ({exc.code}: {err['message'][:120]})")
                else:
                    _log(f"{name}: listing models failed (HTTP {exc.code}), using the ids from models.json")
                continue
            except Exception as exc:  # network trouble: try the configured ids as they are
                _log(f"{name}: listing models failed ({exc}), using the ids from models.json")
                continue
            have = []
            for mi, entry in enumerate(self.models):
                slot = self.slot[(mi, ki)]
                mid = _match(entry, listed)
                if mid is None:
                    slot.update(state="missing", why="not in this key's model list")
                    continue
                info = listed[mid]
                slot.update(id=mid, verified=True,
                            **{"in": int(info.get("inputTokenLimit") or DEFAULT_INPUT_LIMIT),
                               "out": int(info.get("outputTokenLimit") or DEFAULT_OUTPUT_LIMIT)})
                have.append(entry["name"] + ("" if mid == entry["id"] else f" ({mid})"))
            _log(f"{name}: active, {len(have)}/{len(self.models)} models: {', '.join(have) or 'none'}")

    # ----------------------------------------------------------------- state

    def _kill_key(self, ki, why):
        if ki in self.key_dead:
            return
        self.key_dead[ki] = why
        self._event(f"key {ki + 1} no longer used: {why}")
        if len(self.key_dead) == len(self.keys):
            self._stop("every API key was refused")

    def _stop(self, why):
        if not self.stopped:
            self.stopped = why
            self._event(f"AI stopped for the rest of the run: {why}")

    def _set(self, mi, ki, state, why, seconds=0.0):
        slot = self.slot[(mi, ki)]
        slot.update(state=state, why=why, until=time.time() + seconds if seconds else 0.0)
        name = self.models[mi]["name"]
        if state == "cooldown":
            _log(f"{name} key {ki + 1}: {why}, rest {seconds:.0f}s")
        else:
            self._event(f"{name} key {ki + 1}: {why}")

    def _model_cooldown(self, mi, seconds, why):
        self.model_until[mi] = time.time() + seconds
        _log(f"{self.models[mi]['name']}: {why}, all keys rest {seconds:.0f}s")

    def _usable(self, mi, ki):
        if ki in self.key_dead:
            return False
        slot = self.slot[(mi, ki)]
        if slot["state"] in ("missing", "exhausted"):
            return False
        now = time.time()
        return slot["until"] <= now and self.model_until.get(mi, 0) <= now

    def _alive(self, mi, ki):
        return ki not in self.key_dead and self.slot[(mi, ki)]["state"] not in ("missing", "exhausted")

    def _model_alive(self, mi):
        return any(self._alive(mi, ki) for ki in range(len(self.keys)))

    def _soonest(self, mis, est=0):
        """Seconds until a slot of one of these models that can take a prompt of
        ``est`` tokens can be used again."""
        now, best = time.time(), None
        for mi in mis:
            for ki in range(len(self.keys)):
                if not self._alive(mi, ki) or est > self.slot[(mi, ki)]["in"] * 0.9:
                    continue
                wait = max(self.slot[(mi, ki)]["until"], self.model_until.get(mi, 0)) - now
                wait = max(wait, 0.0)
                if best is None or wait < best:
                    best = wait
        return best

    def _rotation(self, mi):
        n = len(self.keys)
        start = self.next_key.get(mi, 0)
        return [(start + i) % n for i in range(n)]

    def _check_budget(self):
        if not self.stopped and time.time() - self.started > self.budget:
            self._stop(f"AI time budget ({self.budget // 60} minutes) used up")

    @property
    def available(self):
        self._check_budget()
        if self.stopped:
            return False
        return any(self._model_alive(mi) for mi in range(len(self.models)))

    # --------------------------------------------------------------- request

    def generate(self, prompt, system=None, kind="normal", skip=()):
        """Ask the chain of ``kind`` ("normal" or "complex"). Returns a Result."""
        if not self.available:
            return Result("unavailable", note=self.stopped or "every model is used up")
        plan = self.cfg[kind]
        order = [self.index[n] for n in plan["order"]
                 if n in self.index and n not in skip and self.models[self.index[n]]["id"] not in skip]
        est = _estimate(prompt) + _estimate(system)
        if est > self.limits["max_prompt_tokens"]:
            return Result("too_large", note=f"about {est} tokens, limit {self.limits['max_prompt_tokens']}")
        req = {"kind": kind, "est": est, "bad": 0, "blocked": 0, "timeouts": {},
               "too_large": False, "truncated": False}
        done = set()  # models that cannot answer this prompt (bad, blocked, empty, too large)
        deadline = time.time() + self.limits["request_wait_seconds"]
        while True:
            for mi in order:
                while mi not in done:
                    self._check_budget()
                    if self.stopped:
                        return Result("unavailable", note=self.stopped)
                    keys = [ki for ki in self._rotation(mi) if self._usable(mi, ki)]
                    fits = [ki for ki in keys if est <= self.slot[(mi, ki)]["in"] * 0.9]
                    if keys and not fits:
                        req["too_large"] = True
                        done.add(mi)
                        break
                    outcome = None
                    for ki in fits:
                        outcome, payload = self._call(mi, ki, prompt, system, plan, req)
                        if outcome == OK:
                            entry = self.models[mi]
                            self.usage[entry["name"]] = self.usage.get(entry["name"], 0) + 1
                            return Result(OK, text=payload, model=entry["name"],
                                          lite=bool(entry.get("lite")) and plan.get("lite_needs_review", False))
                        if outcome == STOP:
                            return Result(payload, note=f"{self.models[mi]['name']}: {payload}")
                        if outcome == NEXT_MODEL:
                            break
                    if outcome == NEXT_MODEL:
                        if self.model_until.get(mi, 0) <= time.time():
                            done.add(mi)
                        break
                    if not plan.get("wait_for_better_model"):
                        break
                    wait = self._soonest([mi], est)
                    if wait is None or wait > self.limits["max_wait_seconds"] or time.time() + wait > deadline:
                        break
                    _log(f"{self.models[mi]['name']}: waiting {wait:.0f}s for a free key")
                    time.sleep(wait + random.uniform(0.5, 2.0))
            # nothing answered: wait for the soonest slot anywhere in the chain
            wait = self._soonest([mi for mi in order if mi not in done], est)
            if wait is None or wait > self.limits["max_wait_seconds"] or time.time() + wait > deadline:
                break
            _log(f"every model is busy, waiting {wait:.0f}s")
            time.sleep(wait + random.uniform(0.5, 2.0))
        if req["too_large"]:
            return Result("too_large", note="prompt is over the model input limit")
        if req["truncated"]:
            return Result("truncated", note="answer is over the model output limit")
        return Result("unavailable", note=self.stopped or "every model is busy or used up")

    def _body(self, prompt, system, plan, mi, max_out):
        config = {"maxOutputTokens": max_out}
        if plan.get("thinking") and mi not in self.no_thinking:
            config["thinkingConfig"] = {"thinkingLevel": plan["thinking"]}
        body = {"contents": [{"role": "user", "parts": [{"text": prompt}]}],
                "generationConfig": config}
        if system:
            body["systemInstruction"] = {"parts": [{"text": system}]}
        return body

    def _call(self, mi, ki, prompt, system, plan, req):
        slot = self.slot[(mi, ki)]
        name = self.models[mi]["name"]
        url = f"{API}/models/{slot['id']}:generateContent"
        for attempt in range(4):
            body = self._body(prompt, system, plan, mi, slot["out"])
            self.calls += 1
            try:
                data = _request(url, self.keys[ki], body, timeout=plan.get("timeout_seconds", 120))
            except urllib.error.HTTPError as exc:
                outcome = self._on_http_error(mi, ki, _parse_error(exc), req, attempt, body)
                if outcome[0] == RETRY:
                    continue
                return outcome
            except Exception as exc:  # Cancelled is a BaseException and passes through
                if _is_timeout(exc):
                    return self._on_timeout(mi, ki, req)
                self.net_failures += 1
                if self.net_failures >= self.limits["network_failures_to_stop"]:
                    self._stop(f"network to Google keeps failing ({exc})")
                    return STOP, "unavailable"
                _log(f"{name} key {ki + 1}: network error ({exc}), retrying")
                time.sleep(2 ** (attempt + 1) + random.uniform(0, 1))
                continue
            self.net_failures = 0
            blocked = (data.get("promptFeedback") or {}).get("blockReason")
            reason = ((data.get("candidates") or [{}])[0]).get("finishReason", "")
            if blocked or reason in BLOCK_REASONS:
                req["blocked"] += 1
                self._event(f"{name}: answer blocked ({blocked or reason})")
                return (STOP, "blocked") if req["blocked"] >= 2 else (NEXT_MODEL, None)
            if reason == "MAX_TOKENS":
                req["truncated"] = True
                self._event(f"{name}: answer cut off (output limit {slot['out']} tokens)")
                return STOP, "truncated"
            text = _text(data)
            if not text:
                self._event(f"{name} key {ki + 1}: empty answer ({reason or 'no reason given'})")
                return NEXT_MODEL, None
            slot.update(answers=slot["answers"] + 1, strikes=0, state="ok", why="")
            self.next_key[mi] = (ki + 1) % len(self.keys)
            return OK, text
        self._set(mi, ki, "cooldown", "repeated failures", 60)
        return NEXT_KEY, None

    def _on_timeout(self, mi, ki, req):
        count = req["timeouts"].get(mi, 0) + 1
        req["timeouts"][mi] = count
        if count >= 2:
            self._model_cooldown(mi, 120, "request timed out twice")
            return NEXT_MODEL, None
        self._set(mi, ki, "cooldown", "request timed out", 120)
        return NEXT_KEY, None

    def _on_http_error(self, mi, ki, err, req, attempt, body):
        code, status = err["code"], err["status"]
        low = err["message"].lower()
        reasons = " ".join(err["reasons"]).upper()
        quotas = " ".join(err["quotas"]).lower()
        name = self.models[mi]["name"]
        if code == 429:
            if err["quota_value"] == "0" or "limit: 0" in low:
                self._set(mi, ki, "missing", "this key has no quota for this model")
                return NEXT_KEY, None
            if "token" in quotas and err["quota_value"] and err["quota_value"].isdigit() \
                    and req["est"] > int(err["quota_value"]) * 0.9:
                req["too_large"] = True
                self._event(f"{name}: prompt is larger than the tokens-per-minute limit ({err['quota_value']})")
                return NEXT_MODEL, None
            delay = err["delay"]
            if "perday" in quotas or "per day" in low or (delay and delay > self.limits["long_wait_seconds"]):
                self._set(mi, ki, "exhausted", "daily quota used up")
                return NEXT_KEY, None
            slot = self.slot[(mi, ki)]
            slot["strikes"] += 1
            if slot["strikes"] >= self.limits["rate_limit_strikes"]:
                self._set(mi, ki, "exhausted", "rate limited again and again")
                return NEXT_KEY, None
            self._set(mi, ki, "cooldown", "per-minute limit", (delay or 60) + random.uniform(0, 3))
            return NEXT_KEY, None
        if code == 401 or "API_KEY_INVALID" in reasons or "api key not valid" in low \
                or "api key expired" in low:
            self._kill_key(ki, f"API key not valid ({code})")
            return NEXT_KEY, None
        if code == 400:
            if status == "FAILED_PRECONDITION":
                self._kill_key(ki, f"cannot be used here: {err['message'][:120]}")
                return NEXT_KEY, None
            if "thinking" in low and "thinkingConfig" in body["generationConfig"]:
                self.no_thinking.add(mi)
                _log(f"{name}: does not take a thinking level, asking without it")
                return RETRY, None
            if "token" in low and any(w in low for w in ("exceed", "too long", "maximum", "too large")):
                req["too_large"] = True
                self._event(f"{name}: prompt is over the model input limit")
                return NEXT_MODEL, None
            req["bad"] += 1
            self._event(f"{name}: request refused (400: {err['message'][:160]})")
            return (STOP, "bad_request") if req["bad"] >= 2 else (NEXT_MODEL, None)
        if code == 403:
            if "model" in low and "key" not in low:
                self._set(mi, ki, "missing", "this key may not use this model")
            else:
                self._kill_key(ki, f"access denied (403: {err['message'][:120]})")
            return NEXT_KEY, None
        if code == 404:
            self._set(mi, ki, "missing", "model not found for this key")
            return NEXT_KEY, None
        if code == 499:
            if attempt < 1:
                time.sleep(2)
                return RETRY, None
            self._set(mi, ki, "cooldown", "request cancelled by the server", 30)
            return NEXT_KEY, None
        if code == 503:
            if attempt < 1:
                time.sleep(5 + random.uniform(0, 2))
                return RETRY, None
            self._model_cooldown(mi, 60, "server overloaded (503)")
            return NEXT_MODEL, None
        if code == 504:
            return self._on_timeout(mi, ki, req)
        if code >= 500:
            if attempt < 2:
                time.sleep(2 * (attempt + 1) + random.uniform(0, 1))
                return RETRY, None
            self._set(mi, ki, "cooldown", f"server error {code}", 30)
            return NEXT_KEY, None
        req["bad"] += 1
        self._event(f"{name}: HTTP {code}: {err['message'][:160]}")
        return (STOP, "bad_request") if req["bad"] >= 2 else (NEXT_MODEL, None)

    # ---------------------------------------------------------------- report

    def summary(self):
        table = []
        for mi, entry in enumerate(self.models):
            cells = []
            for ki in range(len(self.keys)):
                slot = self.slot[(mi, ki)]
                if ki in self.key_dead:
                    cells.append("❌ key refused")
                elif slot["state"] == "missing":
                    cells.append("➖ " + slot["why"])
                elif slot["state"] == "exhausted":
                    cells.append(f"⛔ {slot['why']}" + (f" ({_answers(slot['answers'])})" if slot["answers"] else ""))
                else:
                    cells.append(f"✅ {_answers(slot['answers'])}" if slot["answers"] else "✅ ready")
            ids = sorted({self.slot[(mi, ki)]["id"] for ki in range(len(self.keys))})
            table.append({"model": entry["name"], "id": ", ".join(ids), "keys": cells})
        return {
            "keys": len(self.keys),
            "key_names": [n for n, _ in self.key_entries],
            "key_status": ["refused: " + self.key_dead[ki] if ki in self.key_dead else "active"
                           for ki in range(len(self.keys))],
            "models": [m["name"] for mi, m in enumerate(self.models) if self._model_alive(mi)
                       or any(self.slot[(mi, ki)]["answers"] for ki in range(len(self.keys)))],
            "calls": self.calls,
            "answers_by_model": self.usage,
            "table": table,
            "stopped": self.stopped,
            "minutes": round((time.time() - self.started) / 60, 1),
            "events": self.events[-50:],
        }


def _answers(n):
    return f"{n} answer" if n == 1 else f"{n} answers"


def summary_markdown(g):
    """Markdown for a Gemini summary: key status and the model x key table."""
    lines = []
    if not g or not g.get("keys"):
        return ["- No Gemini API key: everything was done with the rule-based resolver (no AI)."]
    for name, status in zip(g.get("key_names") or [], g.get("key_status") or []):
        lines.append(f"- `{name}`: {status}")
    lines.append(f"- Gemini requests: {g.get('calls', 0)}, AI time: {g.get('minutes', '-')} minutes")
    used = g.get("answers_by_model") or {}
    lines.append("- Answers per model: " + (", ".join(f"{k}: {v}" for k, v in used.items()) or "none"))
    if g.get("stopped"):
        lines.append(f"- AI stopped: {g['stopped']}")
    table = g.get("table") or []
    if table:
        n = len(table[0]["keys"])
        lines.append("")
        lines.append("| Model | " + " | ".join(f"Key {i + 1}" for i in range(n)) + " |")
        lines.append("|---|" + "---|" * n)
        for row in table:
            lines.append(f"| {row['model']} (`{row['id']}`) | " + " | ".join(row["keys"]) + " |")
    events = g.get("events") or []
    if events:
        lines.append("")
        lines.append("<details><summary>Recent events</summary>\n")
        for e in events[-15:]:
            lines.append(f"- {e}")
        lines.append("\n</details>")
    return lines


def main():
    ap = argparse.ArgumentParser(description="Check the Gemini keys and models.")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--ping", choices=["none", "one", "all"], default="one",
                    help="send a tiny request: none, one per key (the last model), or every model per key")
    args = ap.parse_args()
    if not args.check:
        ap.print_help()
        return
    install_cancel_handler()
    g = Gemini(job="check")
    if args.ping != "none" and g.keys:
        plan = {"thinking": "low", "timeout_seconds": 60}
        for ki in range(len(g.keys)):
            if ki in g.key_dead:
                continue
            targets = [mi for mi in range(len(g.models)) if g._alive(mi, ki)]
            if args.ping == "one":
                targets = targets[-1:]
            for mi in targets:
                req = {"kind": "check", "est": 10, "bad": 0, "blocked": 0, "timeouts": {},
                       "too_large": False, "truncated": False}
                outcome, _ = g._call(mi, ki, "Reply with the single word OK.", None, plan, req)
                if outcome == OK:
                    g.usage[g.models[mi]["name"]] = g.usage.get(g.models[mi]["name"], 0) + 1
                _log(f"ping {g.models[mi]['name']} key {ki + 1}: {'OK' if outcome == OK else outcome}")
    text = "## Gemini API key check\n\n" + "\n".join(summary_markdown(g.summary())) + "\n"
    print(text)
    out = os.environ.get("GITHUB_STEP_SUMMARY")
    if out:
        with open(out, "a", encoding="utf-8") as fh:
            fh.write(text)
    working = len(g.keys) - len(g.key_dead)
    sys.exit(0 if working else 1)


if __name__ == "__main__":
    main()
