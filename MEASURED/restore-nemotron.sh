#!/bin/bash
# Restore Nemotron 3.5 Lightning 30B-A3B NVFP4 on rtx (:8003) after the MiniCPM solo leg.
# Captured 2026-12-30 from the live systemd transient unit nvfp4-tf148-service.service.
# Unit: /run/systemd/transient/nvfp4-tf148-service.service, ExecStart="/root/tf148-serve-262k.sh"
# Original cmdline (pid 983): /root/tensorfold-1.4.8-linux-aarch64/bin/tensorfold-native serve
#   /mnt/c/Users/orion/.cache/huggingface/hub/models--nvidia--NVIDIA-Nemotron-3.5-Lightning-30B-A3B-NVFP4/snapshots/bee7596271d1495f6992ae224aefde4410e816b8
#   --name nvfp4-30b --port 8003 --host 127.0.0.1 --context 262144 --parallel 8 --backend cuda
#   --allowed-host 100.78.225.39 --allowed-host 192.168.8.137 --allowed-host gsgun-rtx --metrics-open
set -u
if curl -s -m 5 http://127.0.0.1:8003/health >/dev/null 2>&1; then
  echo "already up on :8003"
else
  systemctl start nvfp4-tf148-service.service
fi
for i in $(seq 1 60); do
  H=$(curl -s -m 5 http://127.0.0.1:8003/health 2>/dev/null) || { sleep 5; continue; }
  echo "$H" | grep -q '"status": "ok"' || { sleep 5; continue; }
  MBS=$(echo "$H" | python3 -c 'import json,sys; print(json.load(sys.stdin)["max_batch_size"])')
  echo "health ok max_batch_size=$MBS"
  [ "$MBS" = "8" ] && { echo GATE-PASS; exit 0; }
  echo GATE-FAIL; exit 1
done
echo GATE-TIMEOUT; exit 2
