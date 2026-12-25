# -*- coding: utf-8 -*-
"""Wire protocol shared by the zKatana-LF service and its clients.

Request:  {"v":1, "seq":7, "data": { ... }}
Success:  {"ok":true, "v":1, "api":"katana.crawl", "data":{...}, "meta":{...}}
Failure:  {"ok":false,"v":1, "api":"katana.crawl", "error":{"code","message","detail"}, "meta":{...}}
"""

from __future__ import annotations

import json
import time
from typing import Any, Dict, Optional, Tuple

PROTOCOL_VERSION = 1

E_BAD_REQUEST = "BAD_REQUEST"
E_INVALID_URL = "INVALID_URL"
E_INVALID_RULE = "INVALID_RULE"
E_BACKEND_UNAVAILABLE = "BACKEND_UNAVAILABLE"
E_JOB_TIMEOUT = "JOB_TIMEOUT"
E_JOB_FAILED = "JOB_FAILED"
E_TOO_MANY_URLS = "TOO_MANY_URLS"
E_HTTP_ERROR = "HTTP_ERROR"
E_BUSY = "BUSY"
E_INTERNAL = "INTERNAL"


class ProtocolError(Exception):
    def __init__(self, code: str, message: str, detail: Optional[str] = None) -> None:
        super().__init__(message)
        self.code = code
        self.message = message
        self.detail = detail


def dumps(obj: Any) -> str:
    return json.dumps(obj, ensure_ascii=False, allow_nan=False, separators=(",", ":"))


def _meta(api: str, uid: str, started: float) -> Dict[str, Any]:
    return {
        "elapsed_ms": round((time.perf_counter() - started) * 1000.0, 3),
        "uid": uid or "",
        "ts": int(time.time()),
        "api": api,
    }


def ok(api: str, data: Any, uid: str = "", started: Optional[float] = None) -> Dict[str, Any]:
    return {"ok": True, "v": PROTOCOL_VERSION, "api": api, "data": data if data is not None else {},
            "meta": _meta(api, uid, started if started is not None else time.perf_counter())}


def error(api: str, code: str, message: str, detail: Optional[str] = None, uid: str = "", started: Optional[float] = None) -> Dict[str, Any]:
    err: Dict[str, Any] = {"code": code, "message": message}
    if detail:
        err["detail"] = detail[-1500:]
    return {"ok": False, "v": PROTOCOL_VERSION, "api": api, "error": err,
            "meta": _meta(api, uid, started if started is not None else time.perf_counter())}


def parse_request(body: Any) -> Tuple[Dict[str, Any], Optional[int]]:
    if body is None:
        return {}, None
    if isinstance(body, (bytes, bytearray)):
        body = bytes(body).rstrip(b"\x00").decode("utf-8", errors="replace")
    if isinstance(body, str):
        text = body.strip("\x00").strip()
        if not text:
            return {}, None
        try:
            body = json.loads(text)
        except Exception as exc:  # noqa: BLE001
            raise ProtocolError(E_BAD_REQUEST, "request body is not valid JSON: %s" % exc)
    if not isinstance(body, dict):
        raise ProtocolError(E_BAD_REQUEST, "request body must be a JSON object")
    seq = body.get("seq")
    if isinstance(seq, bool) or not isinstance(seq, int):
        seq = None
    if "data" in body:
        data = body.get("data")
        if data is None:
            return {}, seq
        if not isinstance(data, dict):
            raise ProtocolError(E_BAD_REQUEST, "'data' must be a JSON object")
        return data, seq
    return {k: v for k, v in body.items() if k not in ("v", "seq", "api")}, seq


def classify(exc: BaseException) -> Tuple[str, str, str]:
    if isinstance(exc, ProtocolError):
        return exc.code, exc.message, exc.detail or ""
    name = type(exc).__name__
    text = str(exc) or name
    return E_INTERNAL, text, ""