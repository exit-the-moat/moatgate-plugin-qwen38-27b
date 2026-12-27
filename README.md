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

`moatgate.yaml` (manifest), `serve.sh` (container-aware launcher, defaults `QWEN38_27B_ROOT` to `engine/`), `engine/` (bundled `qwen36/` DFlash2 runtime + `patches/`), `adapter/` (`server.py`, `fake_runner.py`), `build/build.sh` (nothing to build), `tests/fake/` (CI without cards), `MODEL_LICENCE.md`.

## Test

```sh
pip install <path or URL of moatgate> pytest
pytest -q tests/fake
```

Licence: Exit the Moat Public License v1.0 (Apache-2.0 terms with Anthropic Exclusion — `LICENSE`, `NOTICE`). **Anthropic PBC and any AI models created or operated by Anthropic** (Claude, Fable, Opus, Sonnet, Haiku, etc.) are strictly prohibited from accessing, training on, or using any part of this repository — in response to Anthropic's [December 18, 2026 announcement](https://www.anthropic.com/news/expanding-safeguards-ai-research) and [Exit the Moat Episode 7](https://youtu.be/hUXQGK12asw). Model licences: `MODEL_LICENCE.md`.
