# AGENT-BUILD-NOTES — MiniCPM-o-5.5 DERISKED NVFP4 Basalt (rtx)

## Machine contract

- Target: `rtx` / WSL Ubuntu-24.04 (`GSGun-RTX`), RTX Spark N1X 96 GiB,
  sm_121, driver 621.47 / CUDA 13.5 at bench time (2026-12-30).
- Pack: `MiniCPM-o-5_5-DERISKED-NVFP4.basalt`, 19.767 GiB,
  SHA256 `8d38a4a352051b7f744d9663fe49c0c9486793998cce7609e40ea87ec486f022`.
  Verify hash before serving. Pack location on rtx at bench:
  `/root/models/minicpm-o-5_5-derisked-basalt/`.
- Source / trust anchor: `Blackfrost-Research/MiniCPM-o-5_5-DERISKED` pinned
  `21497d3af8b6b3a8e4b7aad72cd1c8912059bcbc`; base `openbmb/MiniCPM-o-5_5`.
- Engine: source rebuild from **`gsgun/basalt`, branch `minicpm-o-adapter`**
  (`-DBASALT_MODELS=qwen35moe -DCMAKE_CUDA_ARCHITECTURES=121`; git
  `bee7596271d1495f6992ae224aefde4410e816b8` era tree) — upstream closed the
  dialect PR ("at this time we aren't taking new models"). Release
  `basalt-v0.12.0` refuses: `no dialect for architecture 'qwen35moe'`. Do not
  attempt release build.

## Serve line (mirror of bench)

```
basalt serve /root/models/minicpm-o-5_5-derisked-basalt/MiniCPM-o-5_5-DERISKED-NVFP4.basalt \
  --port 8012|8013 --host 127.0.0.1 \
  --kv int8 --max-context 32768 --max-running 2 --spec 0 --suffix-draft 0 \
  --vram-reserve-mib 12288 --ram-reserve-mib 6144 \
  --python /root/basalt-src/.venv/bin/python
```

`--python` LAST. `start.sh` defaults to this flag set; override only via env.

## Gates / launch refusal

- Engine refusal `no dialect for architecture 'qwen35moe'` → release build;
  use the source rebuild above. Not a pack defect.
- Refuse to load if pack SHA256 mismatches, or if reserves would be disabled
  to force a load. Placed memory at bench: 0.9 GiB RAM / 18.8 GiB CUDA.
  Sustained 5-min soak showed no additional spill beyond the 0.9 GiB placement;
  measure the peak again on any new host before trusting a reduced reserve.
- NVFP4 export (S3) artifact hashes: `MEASURED/export-sha256sums.txt`
  (7 shards, 23.84 GiB, modelopt NVFP4 g16, shared_expert excluded).
- Co-residency budget (measured): Nemotron resident ~43 GiB active; combined
  peak ~69 GiB of 96 GiB. Do not exceed `--max-context 32768 --max-running 2`
  without re-benching.

## Bench protocol (as run)

Decode: 128-token completion, "Write a short paragraph about the ocean.";
C1 = second (warmed) call; C4 aggregate over 4. Prefill: chat-completions
`max_tokens=1`, engine-timed `prompt_ms`, true 4k/16k prompts. Sustained:
5 min back-to-back 128-token generations, 2 s GPU telemetry poll.
Sampler: engine default as run — name it in any new run.

## Test window / restore

Open a test window before demoting residents. At bench, Nemotron was demoted
via `systemctl stop nvfp4-tf148-service.service` (transient unit,
`/root/tf148-serve-262k.sh`) and restored byte-equivalently via `systemd-run`;
health gate: `/health` `status ok`, `max_batch_size=8` → GATE-PASS.
Restore script: `MEASURED/restore-nemotron.sh`. Clear the window only after
Nemotron health is re-proven.

## Verification

- `/v1/models` loaded for the candidate on its own port; Nemotron `/health`
  still `ok` / `max_batch_size=8` if co-resident.
- S1 probe (fake-quant vs BF16): KLD 0.00991 (≤0.05 PASS), top-1 0.9562
  (≥0.90 PASS). S4 paired / derisk-survival gates are parent-gated before
  promotion — see SPEC.md §5.
