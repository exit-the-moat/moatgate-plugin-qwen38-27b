# moatgate-plugin-qwen38-27b

A [Moatgate](https://github.com/exit-the-moat/moatgate) plugin: **Qwen 3.8 27B with DFlash2** (lossless
speculative decoding) on one or two Tenstorrent p150a cards. OpenAI chat and the Messages API through Moatgate's
gateway; model name `qwen38`; greedy decoding only.

Status: **skeleton**. The manifest and a fake runner work (Moatgate fake mode, no cards). The real card adapter
around `df_server.py` is a TODO for the tt-metal port (Moatgate roadmap phase 1a).

| Topology | Cards | Concurrent chats | Context | Load (cold / warm) |
|---|---|---|---|---|
| `4card` | 4 linked | 8 | 262,144 per stream | unmeasured |
| `2card` | 2 linked | 8 | 65,536 per stream | 24 / 6 min (dflash2 README) |
| `1card` | 1 | 1 | 40,960 | 17 / 4 min (dflash2 README) |

Measured numbers live in the Episode packages of `exit-the-moat/tenstorrent` with their result files; card DRAM, host
RAM and CPU threads are **unmeasured** until phase 0 and show as such in Moatgate.

## Layout

`moatgate.yaml` (manifest), `adapter/` (`server.py` real runner TODO, `fake_runner.py`), `overlay/` (DFlash2 Python
overlay, TODO), `build/build.sh` (nothing to build), `tests/fake/` (CI without cards), `MODEL_LICENCE.md`.

## Test

```sh
pip install <path or URL of moatgate> pytest
pytest -q tests/fake
```

Licence: Apache-2.0 (`LICENSE`, `NOTICE`). Model licences: `MODEL_LICENCE.md`.
