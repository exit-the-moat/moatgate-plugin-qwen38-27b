"""Real card runner: bridges Moatgate HTTP/SSE routes to Qwen 3.8 27B DFlash2 (df_server.py / serve.sh)."""

from __future__ import annotations

import os
import sys
from pathlib import Path

PLUGIN_DIR = Path(__file__).resolve().parent.parent


def main() -> None:
    if os.environ.get("MOATGATE_FAKE", "").lower() in ("1", "true", "yes"):
        from adapter import fake_runner

        fake_runner.main()
        return

    from moatgate_runner import Runner
    from moatgate_runner.bridge import HttpBridgeAdapter

    r = Runner("qwen38-27b", close_marker=os.environ.get("MOATGATE_CLOSE_MARKER_TEXT", "MOATGATE_CLOSED"))
    bridge = HttpBridgeAdapter(
        r,
        cmd_env_var="MOATGATE_QWEN38_CMD",
        script_candidates=[
            PLUGIN_DIR / "serve.sh",
            PLUGIN_DIR / "engine" / "qwen36" / "ep2_dflash" / "df_server.py",
            PLUGIN_DIR / "adapter" / "df_server.py",
        ],
        health_paths=("/health", "/v1/models"),
        routes=("/v1/chat/completions", "/v1/completions", "/tokenize"),
    )
    try:
        r.run(bridge.load)
    except Exception as exc:  # noqa: BLE001
        sys.stderr.write(f"qwen38-27b bridge error: {exc}\n")
        sys.exit(2)


if __name__ == "__main__":
    main()
