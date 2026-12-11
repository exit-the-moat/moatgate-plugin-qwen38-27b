"""Fake runner for MOATGATE_FAKE=1: behaves like df_server.py from the outside, without cards.

- greedy only: a temperature other than 0 is rejected like df_server.py does (the gateway normally fixes it first);
- the load phases mirror the real ones (mesh open, tensor cache build on the first load per cache key, warm-up);
- the close line matches the real one so the supervisor's clean-close detection is exercised.
"""

import os

from moatgate_runner import Runner
from moatgate_runner.fakes import build_chat, fake_load
from fastapi import Request
from fastapi.responses import JSONResponse


def main() -> None:
    names = os.environ.get("MOATGATE_MODEL_NAMES", "qwen38").split(",")
    r = Runner("qwen38-27b", close_marker="ep2-teardown: mesh closed (fake)")

    @r.app.middleware("http")
    async def greedy_only(request: Request, call_next):
        if request.url.path == "/v1/chat/completions":
            body = await request.json()
            t = body.get("temperature", 0)
            if t not in (0, 0.0):
                return JSONResponse({"error": {"message": "temperature must be 0 (greedy only)",
                                               "type": "invalid_request_error", "param": "temperature"}},
                                    status_code=400)
        return await call_next(request)

    build_chat(r, names)
    topo = os.environ.get("MOATGATE_TOPOLOGY", "1card")
    r.on_close(lambda: r.log(f"closing mesh ({topo})"))
    load_s = 3.5 if topo == "4card" else (3.0 if topo == "2card" else 2.0)
    r.run(lambda rr: fake_load(rr, open_s=1.0, load_s=load_s, warm_s=1.5, cache_s=4.0))


if __name__ == "__main__":
    main()
