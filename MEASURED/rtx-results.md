# rtx MiniCPM-o-5.5 DERISKED NVFP4 — solo & co-resident bench results

Date: 2026-12-30 (PST) · Node: rtx / WSL Ubuntu-24.04 (`GSGun-RTX`, root) · GPU: RTX Spark N1X 96 GiB, sm 12.1, driver 621.47 / CUDA 13.5
Pack: `/root/models/minicpm-o-5_5-derisked-basalt/MiniCPM-o-5_5-DERISKED-NVFP4.basalt` — 19.767 GiB, SHA256 `8d38a4a352051b7f744d9663fe49c0c9486793998cce7609e40ea87ec486f022` (verified vs orion source)

## Engine used (deviation, recorded)

The shipped release build `basalt-v0.12.0-linux-arm64/bin/basalt` (v0.12.0, 240691456 B) **refused the pack**. Verbatim refusal:

```
[server] error   no dialect for architecture 'qwen35moe'
```

(v0.12.0's builtin model set excludes `qwen35moe`; the pack is arch `qwen35moe`.) Rather than disable
reserves to force it — not permitted — the engine was **rebuilt from source on rtx**
(`/root/basalt-src`, same basalt codebase, `-DBASALT_MODELS=qwen35moe -DCMAKE_CUDA_ARCHITECTURES=121`,
Release, Ninja, 12 jobs; `.venv` via `uv sync`). Resulting binary `v0.11.0-dev` (git
`bee7596271d1495f6992ae224aefde4410e816b8` era tree staged from orion `~/basalt-src`), which
`doctor`-clean-loads the pack and accepts every planned flag. `--python` pointed at
`/root/basalt-src/.venv/bin/python` on every serve line (last arg).

## Serve line (both legs, identical)

```
basalt serve /root/models/minicpm-o-5_5-derisked-basalt/MiniCPM-o-5_5-DERISKED-NVFP4.basalt \
  --port 8012|8013 --host 127.0.0.1 \
  --kv int8 --max-context 32768 --max-running 2 --spec 0 --suffix-draft 0 \
  --vram-reserve-mib 12288 --ram-reserve-mib 6144 \
  --python /root/basalt-src/.venv/bin/python
```

## Placed memory (from engine log, not nvidia-smi deltas)

| leg   | placed ram | placed cuda0 | loaded total | source               |
|-------|-----------|--------------|--------------|----------------------|
| solo  | 0.9 GiB   | 18.8 GiB     | 19.7 GiB     | `[server] placed/loaded` lines |
| co-res| 0.9 GiB   | 18.8 GiB     | 19.7 GiB     | `[server] placed/loaded` lines |

Slots: `2 × up to 32768 ctx, others queue` on both legs. Engine also logged
`50929 MiB of VRAM free with everything loaded` (co-resident instance).

## Results

Decode = 128-token completion, "Write a short paragraph about the ocean."; C1 numbers are the
second (warmed) call. Prefill = chat-completions with `max_tokens=1`, engine-timed `prompt_ms`.
Sustained = 5 min of back-to-back 128-token generations with 2 s GPU telemetry poll.

| metric                          | solo          | co-resident (Nemotron resident) |
|---------------------------------|---------------|-------------------------------|
| decode C1 tok/s                 | 75.8          | 74.7 (warm 76.2)              |
| decode C1 TTFT-ish prompt read  | 56.8 ms       | 80.0 ms                       |
| decode C4 aggregate tok/s       | 121.93 (512 tok / 4.199 s) | 122.11 (496 tok / 4.062 s) |
| prefill 4k (4133 tok) tok/s     | 5052.6        | 6444.7                        |
| prefill 16k (16470 tok) tok/s   | 6333.2        | 6250.9                        |
| sustained 5 min avg tok/s       | 76.72         | 71.42                         |
| sustained per-req median tok/s  | 72.7          | 72.5                          |
| sustained requests / tokens     | 181 / 23 159  | 168 / 21 503                  |
| GPU temp range °C               | 55.0 – 82.8   | 60.9 – 80.2                   |
| GPU power range W               | 16.2 – 42.0   | 13.6 – 47.0                   |
| SM clock range MHz              | 1462 – 2353   | 1254 – 2320                   |
| GPU mem range MiB (nvidia-smi)  | 24 337 – 24 369 | 62 499 – 68 981             |

Note: the first solo prefill pass (in `solo-results.json`) used undersized prompts (864 / 3331 tok);
it was rerun at true 4k/16k (`solo-prefill.json`) and those are the numbers in the table. The
co-resident leg used correctly sized prompts from the start.

## Co-residency facts

- Nemotron 3.5 Lightning 30B-A3B NVFP4 stayed resident the whole co-resident leg:
  `/health` `active` 39.7 → 43.3 GiB, `max_batch_size=8` throughout; no restart, no reserve breach.
- Peak combined GPU residency during co-resident sustained: ~69 GiB of 96 GiB (nvidia-smi), i.e.
  the 12 288 MiB explicit `--vram-reserve-mib` was never eaten into.
- Host RAM reserve 6144 MiB never forced a spill (`placed ram 0.9 GiB` both legs).

## Test window & restore (audit trail)

- Window opened before the solo leg: `test_window.py set --nodes rtx --minutes 120 --what "MiniCPM-o co-residency solo leg"`; mirrored to rtx `/tmp/fleet-test-window.json`; cleared after the solo leg (co-resident leg ran with Nemotron resident, i.e. the normal fleet state, no second window needed).
- Nemotron demote: `systemctl stop nvfp4-tf148-service.service` (transient unit, ExecStart `/root/tf148-serve-262k.sh`, original pid 983 cmdline captured to `/root/minicpm-bench/nemotron-cmdline.txt`).
- The transient unit definition disappears on stop, so restore recreated it byte-equivalent:
  `systemd-run --unit=nvfp4-tf148-service --service-type=simple /root/tf148-serve-262k.sh`.
- Health gate after restore: `/health` → `status ok`, `max_batch_size=8` → **GATE-PASS** (script
  `/root/minicpm-bench/restore-nemotron.sh`, mirrored at
  `/home/gsgun/minicpm-o-5_5-derisked-pipeline/bench/rtx-bench-artifacts/restore-nemotron.sh`).
- Final state at handoff: no basalt processes on rtx, ports 8012/8013 free, Nemotron `status ok`
  `max_batch_size=8` 43.3 GiB active, GPU 46 GiB used / 40.2 °C. Test window cleared.

## Raw artifacts

- rtx: `/root/minicpm-bench/{solo,cores}-results.json`, `solo-prefill.json`, `solo-server.log`,
  `cores-server.log`, `restore-nemotron.sh`, `nemotron-cmdline.txt`, engine log
  `/root/.cache/basalt/0d588a644d295167/engine.log`.
- Strix mirror: `/tmp/rtx-bench-raw.txt` (concatenated raw JSON), restore script under `bench/rtx-bench-artifacts/`.
