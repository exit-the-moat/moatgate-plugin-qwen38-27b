"""Real runner: wraps `df_server.py` (qwen38-27b-p150-dflash2) behind the Drawbridge runner contract.

TODO(phase 1a/2, needs the cards; another worker does this on the server):
- vendor or import the DFlash2 overlay (`qwen36/` over the tt-metal tree's copy, `patches/model_config.py` for 2 cards)
  into `overlay/` and put it first on PYTHONPATH, as `serve.sh` mounts it today;
- start df_server's ThreadingHTTPServer on the address in DRAWBRIDGE_SOCKET (tcp:127.0.0.1:PORT) instead of TCP 8080;
- map df_server's load log lines to phases (the manifest's `phases`) and expose /health and /ready
  (df_server already has /v1/models; /ready = model loaded and the warm-up request done);
- pass `tools` to apply_chat_template (df_server.py:1064/1132/1145) so the gateway's qwen3 tool parser has calls to parse;
- keep the SIGTERM clean close (df_server.py:1228-1261) and print its close line (manifest close_marker);
- TT_VISIBLE_DEVICES and DRAWBRIDGE_CACHE_DIR come from the supervisor; the tensor cache goes to DRAWBRIDGE_CACHE_DIR.
"""

import sys


def main() -> None:
    sys.stderr.write("qwen38-27b: the real card adapter is not implemented yet (phase 1a). "
                     "Run Drawbridge with DRAWBRIDGE_FAKE=1 to use the fake runner.\n")
    sys.exit(2)


if __name__ == "__main__":
    main()
