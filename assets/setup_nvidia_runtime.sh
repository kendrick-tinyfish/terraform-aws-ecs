#!/usr/bin/env bash
#
# Make "nvidia" the default Docker runtime so the CloudWatch agent daemon
# container can reach the host's nvidia-smi (via NVIDIA_VISIBLE_DEVICES=all)
# without reserving a whole GPU. This runs on every ASG instance at boot when
# enable_gpu_metrics = true. It requires a GPU AMI where the NVIDIA driver and
# the nvidia-container-runtime are already installed on the host.
#
# The daemon.json is merged (not overwritten) so any existing keys the AMI ships
# are preserved. The script is idempotent: re-running it is a no-op.
set -euo pipefail

DAEMON_JSON=/etc/docker/daemon.json

python3 - "${DAEMON_JSON}" <<'PY'
import json
import os
import sys

path = sys.argv[1]
data = json.load(open(path)) if os.path.exists(path) else {}

runtimes = data.setdefault("runtimes", {})
runtimes.setdefault("nvidia", {"path": "nvidia-container-runtime", "runtimeArgs": []})
data["default-runtime"] = "nvidia"

with open(path, "w") as handle:
    json.dump(data, handle, indent=2)
PY

# Apply the runtime change, then reconcile the ECS agent against the restarted
# Docker daemon so task placement continues cleanly.
systemctl restart docker
systemctl restart ecs
