# -*- coding: utf-8 -*-
"""Configuration for the zKatana-LF service (App "Katana", endpoint ipc:katana)."""

from __future__ import annotations

import json
import os
import shutil
from typing import Any, Dict, Optional

SERVICE_APP_NAME = "Katana"
SERVICE_DESCRIPTION = "zKatana-LF next-generation crawling and URL discovery service (projectdiscovery/katana backend)"
DEFAULT_ENDPOINT = "ipc:katana"
DEFAULT_VERSION = "0.1.0"
BACKEND_VERSION = "v1.9.0"

API_INFO = "katana.info"
API_HEALTH = "katana.health"
API_PING = "katana.ping"
API_BYE = "katana.bye"
API_SHUTDOWN = "katana.shutdown"
API_CRAWL = "katana.crawl"
API_ENDPOINTS = "katana.endpoints"
API_FORMS = "katana.forms"
API_TECH = "katana.tech"
API_SECURITY = "katana.security"
API_SCOPE = "katana.scope"
API_SITEMAP = "katana.sitemap"
API_BATCH = "katana.batch"

ALL_APIS = (
    API_INFO,
    API_HEALTH,
    API_PING,
    API_BYE,
    API_SHUTDOWN,
    API_CRAWL,
    API_ENDPOINTS,
    API_FORMS,
    API_TECH,
    API_SECURITY,
    API_SCOPE,
    API_SITEMAP,
    API_BATCH,
)


def _find_root() -> str:
    here = os.path.dirname(os.path.abspath(__file__))
    return os.path.dirname(os.path.dirname(here))


def default_config() -> Dict[str, Any]:
    return {
        "app": SERVICE_APP_NAME,
        "endpoint": DEFAULT_ENDPOINT,
        "version": DEFAULT_VERSION,
        "spool_dir": "",
        "max_parallel": 3,
        "job_timeout_s": 150,
        "worker_exe": "",
        "log_dir": "",
    }


def load_config(path: Optional[str] = None) -> Dict[str, Any]:
    cfg = default_config()
    root = _find_root()
    cfg["root"] = root
    cand = path or os.environ.get("KATANA_LF_CONFIG") or os.path.join(root, "config", "service.json")
    if cand and os.path.isfile(cand):
        with open(cand, "r", encoding="utf-8-sig") as f:
            data = json.load(f)
        if isinstance(data, dict):
            cfg.update(data)
    local = os.path.join(root, "config", "service.local.json")
    if os.path.isfile(local):
        try:
            with open(local, "r", encoding="utf-8-sig") as f:
                data = json.load(f)
            if isinstance(data, dict):
                cfg.update(data)
        except Exception:  # noqa: BLE001
            pass
    cfg["log_dir"] = cfg.get("log_dir") or os.path.join(root, "logs")
    cfg["spool_dir"] = cfg.get("spool_dir") or os.path.join(root, "spool")
    return cfg


def ensure_lingofuse_importable() -> str:
    root = _find_root()
    deploy = os.path.join(root, "deploy")
    if os.name == "nt" and os.path.isdir(deploy):
        try:
            os.add_dll_directory(deploy)
        except Exception:  # noqa: BLE001
            pass
        os.environ["PATH"] = deploy + os.pathsep + os.environ.get("PATH", "")
    return deploy


def find_worker_exe(cfg: Dict[str, Any]) -> str:
    """Locate the compiled katana executable (projectdiscovery/katana CLI)."""
    env = os.environ.get("KATANA_LF_EXE", "").strip()
    if env and os.path.isfile(env):
        return env
    root = cfg.get("root") or _find_root()
    cands = []
    cfg_exe = str(cfg.get("worker_exe") or "").strip()
    if cfg_exe:
        cands.append(cfg_exe if os.path.isabs(cfg_exe) else os.path.join(root, cfg_exe))
    if os.name == "nt":
        cands += [os.path.join(root, "deploy", "katana.exe"), os.path.join(root, "bin", "katana.exe")]
    else:
        cands += [os.path.join(root, "deploy", "katana"), os.path.join(root, "bin", "katana")]
    found = shutil.which("katana")
    if found:
        cands.append(found)
    for p in cands:
        if p and os.path.isfile(p):
            return p
    return ""