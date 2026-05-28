#!/usr/bin/env python3
"""HTTPS API healthcheck for the Satisfactory dedicated server.

POSTs the unauthenticated `HealthCheck` function to the server's
HTTPS management API (`/api/v1`) on HEALTHCHECK_HOST:GAME_PORT and
exits 0 only if the server replies with `"health": "healthy"` within
HEALTHCHECK_TIMEOUT seconds. Exit 1 otherwise.

The server uses a self-signed TLS cert by default, so verification is
disabled — this probe checks reachability + liveness, not identity.

Pure stdlib (http.client + json + ssl), no fork/exec.
"""
from __future__ import annotations

import http.client
import json
import os
import socket
import ssl
import sys

HOST = os.environ.get("HEALTHCHECK_HOST", "127.0.0.1")
PORT = int(os.environ.get("GAME_PORT", "7777"))
TIMEOUT = float(os.environ.get("HEALTHCHECK_TIMEOUT", "5"))


def probe() -> int:
    body = json.dumps({"function": "HealthCheck", "data": {"clientCustomData": ""}})

    # The dedicated server uses a self-signed cert. We're not asserting
    # identity, only that the server is up and the API loop is alive.
    ctx = ssl.create_default_context()
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE

    try:
        conn = http.client.HTTPSConnection(HOST, PORT, timeout=TIMEOUT, context=ctx)
        conn.request(
            "POST",
            "/api/v1",
            body=body,
            headers={"Content-Type": "application/json"},
        )
        resp = conn.getresponse()
        raw = resp.read()
    except (socket.timeout, OSError, ssl.SSLError, http.client.HTTPException) as exc:
        print(f"healthcheck: FAIL {HOST}:{PORT} ({type(exc).__name__}: {exc})", file=sys.stderr)
        return 1
    finally:
        try:
            conn.close()
        except Exception:
            pass

    if resp.status != 200:
        print(f"healthcheck: HTTP {resp.status} from {HOST}:{PORT}", file=sys.stderr)
        return 1

    try:
        payload = json.loads(raw)
    except (json.JSONDecodeError, ValueError):
        print(f"healthcheck: non-JSON reply: {raw[:120]!r}", file=sys.stderr)
        return 1

    health = (payload.get("data") or {}).get("health")
    if health != "healthy":
        print(f"healthcheck: unexpected health={health!r} payload={payload!r}", file=sys.stderr)
        return 1

    return 0


if __name__ == "__main__":
    sys.exit(probe())
