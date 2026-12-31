# rtx MiniCPM-o-5.5 DERISKED NVFP4 — tuning ladder

Date: 2026-12-31 (PST) · Node: rtx / WSL Ubuntu-24.04 · GPU: RTX Spark N1X 96 GiB, sm 12.1
Pack: `/root/models/minicpm-o-5_5-derisked-basalt/MiniCPM-o-5_5-DERISKED-NVFP4.basalt`
Engine: source build `/root/basalt-src/bin/basalt` (v0.11.0-dev, git bee75962 era; serves arch `qwen35moe`).

## Test window / co-residency

- Window opened: `test_window.py set --nodes rtx --minutes 90 --what "MiniCPM-o ladder bench"` (until 08:28 PST).
- **Nemotron was never demoted.** All rungs ran co-resident with Nemotron 3.5 Lightning 30B-A3B NVFP4+MTP resident on TensorFold :8003. At every rung's start and end, `/health` returned `status ok`, `max_batch_size 8`, `active ≈ 48.8 GiB` — unchanged throughout.
- The window registry is clean (`status: NONE`) at write-up; no restore was needed since Nemotron was never stopped.

## Harness note (read first)

The ladder harness's first version had a `build_flags` recursion bug: overrides were applied to a copy of the base flags and then discarded on recursion, so the first four rungs (spec-16, spec-4, spec-32, kv-fp8) actually ran the baseline flags. The bug was caught from the recorded flag lists, fixed, and the four rungs re-run with the real flags. The remaining rungs (ctx-65536, ctx-131072) were executed after the fix and the server started successfully, but **rtx SSH went down before their bench JSONs could be retrieved** (see below). `max-running-4` was never run.

Reserves were **not** lowered on any rung: `--vram-reserve-mib 12288`, `--ram-reserve-mib 6144` on every start.

## Rung results

Baseline (control, `--kv int8 --max-context 32768 --max-running 2 --spec 0 --suffix-draft 0`, reserves as above):

| metric | value |
|---|---|
| decode C1 (warmed) | 72.4 tok/s |
| decode C4 aggregate | 131.53 tok/s (512 tok / 3.9 s) |
| prefill 4k (4133 tok) | 6700.7 tok/s |
| prefill 16k (16470 tok) | 5944.1 tok/s |
| placed | ram 0.9 GiB, cuda0 18.8 GiB (loaded 19.7 GiB) |
| KV pool (engine log) | 28.24 GiB, 2,871,507 positions @ 10.3 KiB |

### A) `--spec` (with `--suffix-draft 0`, one variable at a time)

| rung | outcome |
|---|---|
| `--spec 16` | **Accepted, but no effect.** Server started; start line reads `verify-window=0 requested-spec=16`. `draft_n=0`, `draft_n_accepted=0` on every request. C1 74.3 (warm 75.6), C4 122.9, prefill 4k 6468.9, 16k 6384.0 — within baseline noise. |
| `--spec 4` | **Accepted, but no effect.** Same `verify-window=0`. `draft_n=0`. C1 73.8 (warm 78.0), C4 127.47, prefill 4k 6472.0, 16k 5985.4. |
| `--spec 32` | **Refused.** Verbatim: `model 'MiniCPM-o-5_5-DERISKED-NVFP4.basalt': … --spec 32: 0 (off) to 16 (requested --kv int8)`. |

The pack has no MTP drafter, so the engine reports `spec: 0` in its `--gpu-plan` for any `--spec` request and runs `verify-window=0`. Speculation cannot engage on this pack regardless of the requested window; the max window the engine will accept is 16.

### B) `--kv` format

| rung | outcome |
|---|---|
| `--kv fp8` | **Refused.** Verbatim: `--kv fp8: invalid value; accepted: fp16 (default), int8, nvfp4, k8v5 (experimental) (requested --kv fp8)`. |

`fp8` is not an accepted KV format for `qwen35moe`. Accepted values: `fp16` (default), `int8`, `nvfp4`, `k8v5` (experimental). No other `--kv` rung was run.

### C) `--max-context`

| rung | outcome |
|---|---|
| `--max-context 65536` | **Clean.** Decode C1 74.3 (warm), C4 127.23, prefill 4k 6418.7, 16k 6309.4. Same KV pool as baseline (28.24 GiB). Within noise of baseline. |
| `--max-context 131072` | **Loads and serves, with KV-pool pressure.** Decode C1 70.3, C4 108.13 (−18% vs baseline), prefill 4k 5855.8, 16k 6511.9. Engine log shows slot-0 swap warnings (`cannot resume at 20 positions ... out of device memory for the array`) — the 12,288 MiB VRAM reserve is felt at 131k. Use 64k for latency-sensitive co-resident serving; 131k works but with swap churn. |

Retrieved 2026-12-31 after the rtx restart; raw JSONs + server logs in
`bench/rtx-ladder-artifacts/`.

### D) `--max-running 4`

**Ran 2026-12-31 after the rtx restart** (co-resident, Nemotron healthy: `status ok`,
`max_batch_size 8`, active 48.3 GiB).

| metric | value |
|---|---|
| Decode C1 | 58.7 tok/s (warm 35.9) |
| Decode C4 aggregate | **157.0 tok/s** (+19% vs baseline 131.53) |
| Prefill 4k | 3850.7 tok/s |
| Prefill 16k | 3402.4 tok/s |
| KV pool | 30.16 GiB, 3,066,460 positions |

Trade: +19% aggregate throughput at 4 concurrent, but single-stream C1 −19%
and prefill roughly halves (4 slots share the KV/attention budget). Good for
batch/aggregate; keep 2 slots for latency-sensitive serving.

## Infrastructure incident

After the ctx-131072 server was stopped, rtx became unreachable over SSH for
~3.5 h (Windows OpenSSH service wedged: Tailscale up, port 22 dead). The
operator **restarted the rtx spark**; SSH returned, Nemotron came back healthy
(`status ok`, `max_batch_size 8`), and both context rungs' bench JSONs plus
`max-running-4` were recovered/run on 2026-12-31.

## Raw artifacts

- rtx: `/root/minicpm-bench/ladder/{baseline,spec-16,spec-4,spec-32,kv-fp8,ctx-65536,ctx-131072}.json` plus matching `-server.log` files; harness at `/root/minicpm-bench/ladder_harness.py`.
- Engine log: `/root/.cache/basalt/0d588a644d295167/engine.log` (KV-pool lines for the completed rungs are quoted above).
