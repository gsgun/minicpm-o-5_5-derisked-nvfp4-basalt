# MEASURED/ — provenance

| File | Source | Notes |
|---|---|---|
| `rtx-results.md` | `bench/rtx-results.md` (rtx bench, 2026-12-30) | Solo + co-resident results, placed memory, telemetry, restore audit trail. Raw JSONs (`solo,cores-results.json`, `solo-prefill.json`, server logs) remain on rtx at `/root/minicpm-bench/` and were not mirrored to this host. |
| `restore-nemotron.sh` | `bench/rtx-bench-artifacts/restore-nemotron.sh` | Byte-equivalent Nemotron restore; health gate `/health` `status ok`, `max_batch_size=8`. |

Not included (not present on this host at draft time): `probe/results/probe.json`
(S1 KLD 0.00991 / top-1 0.9562 — transcribed from SPEC.md §7 only) and the
raw rtx bench JSONs above. Do not synthesize replacements; re-mirror from rtx
before publishing.

Pack fingerprint: `MiniCPM-o-5_5-DERISKED-NVFP4.basalt` SHA256
`8d38a4a352051b7f744d9663fe49c0c9486793998cce7609e40ea87ec486f022`
(19.767 GiB). NVFP4 export artifact: 23.84 GiB / 7 shards — shard hashes
not available on this host; record them before any export-repo upload.
