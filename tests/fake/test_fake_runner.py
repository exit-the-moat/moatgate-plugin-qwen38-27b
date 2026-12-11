import httpx


def test_manifest_valid():
    from pathlib import Path

    from moatgate.plugins.manifest import load_manifest
    m = load_manifest(Path(__file__).resolve().parents[2] / "moatgate.yaml")
    assert m.id == "qwen38-27b" and m.greedy_only
    assert {t.name for t in m.topologies} == {"1card", "2card", "4card"}


def test_chat_greedy_and_stream(runner):
    base, _ = runner
    body = {"model": "qwen38", "messages": [{"role": "user", "content": "hello"}], "temperature": 0}
    r = httpx.post(base + "/v1/chat/completions", json=body, timeout=10)
    assert r.status_code == 200 and r.json()["choices"][0]["message"]["content"]
    r = httpx.post(base + "/v1/chat/completions", json={**body, "temperature": 0.7}, timeout=10)
    assert r.status_code == 400 and "greedy" in r.json()["error"]["message"]
    with httpx.stream("POST", base + "/v1/chat/completions", json={**body, "stream": True}, timeout=10) as s:
        lines = [x for x in s.iter_lines() if x.startswith("data: ")]
    assert lines[-1] == "data: [DONE]"
    assert httpx.post(base + "/tokenize", json={"messages": body["messages"]}).json()["count"] > 0
