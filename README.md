# MiniCPM-o-5.5 DERISKED NVFP4 — Basalt on RTX Spark N1X

Text-only Basalt pack derived from `Blackfrost-Research/MiniCPM-o-5_5-DERISKED`
(pinned `21497d3af8b6b3a8e4b7aad72cd1c8912059bcbc`), base
`openbmb/MiniCPM-o-5_5`. Vision / audio / TTS dropped — **no vision support**.

<!-- BANNER: pending vision-PASS gate. Do not embed banner.webp until generated
     (klein background, distinct scene) and vision_analyze PASS. -->

## Pack

| Item | Value |
|---|---|
| Pack | `MiniCPM-o-5_5-DERISKED-NVFP4.basalt` — 19.767 GiB |
| SHA256 | `8d38a4a352051b7f744d9663fe49c0c9486793998cce7609e40ea87ec486f022` |
| Quantization | Routed experts NVFP4 (g16, modelopt NVFP4_EXPERTS_ONLY); dense/GDN/attn/shared Q8_0; embed BF16; `lm_head` FP8; shared expert excluded from NVFP4 |
| Engine | Basalt source rebuild `-DBASALT_MODELS=qwen35moe` sm_121 (release v0.12.0 refused: `no dialect for architecture 'qwen35moe'`) |

## Measured performance (rtx / RTX Spark N1X 96 GiB, sm_121)

Serve flags: `--kv int8 --max-context 32768 --max-running 2 --spec 0
--suffix-draft 0 --vram-reserve-mib 12288 --ram-reserve-mib 6144`, `--python`
last. Sampler: engine default as run. Decode C1 = second (warmed) 128-token
call; prefill = `max_tokens=1` prompt timing.

| Metric | Solo | Co-resident (Nemotron resident) |
|---|---:|---:|
| Decode C1 tok/s | 75.8 | 74.7 (warm 76.2) |
| Decode C4 aggregate tok/s | 121.93 | 122.11 |
| Prefill 4k tok/s | 5052.6 | 6444.7 |
| Prefill 16k tok/s | 6333.2 | 6250.9 |
| Sustained 5 min avg tok/s | 76.72 | 71.42 |

Quality (S1 probe, fake-quant vs BF16 teacher): KLD **0.00991**, top-1
**0.9562** — both gates pass. Raw artifacts: `MEASURED/` (provenance README).
Co-residency: Nemotron stayed resident, no restart / no reserve breach;
placed 0.9 GiB RAM / 18.8 GiB CUDA.

## Quick start

See `start.sh` (env-defaulted, `--python` last) and `AGENT-BUILD-NOTES.md`
for the machine contract, gates, and restore audit trail. Open a test window
before touching any resident; never disable reserves to force a load.
