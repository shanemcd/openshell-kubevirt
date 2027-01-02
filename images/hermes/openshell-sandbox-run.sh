#!/bin/bash
# Launch openshell-sandbox with the env drop-in produced by ExecStartPre
# (openshell-sandbox-prep-env.sh).
set -euo pipefail

DROPIN_ENV="${OPENSHELL_SUPERVISOR_ENV:-/run/openshell/supervisor.env}"

if [ -f "$DROPIN_ENV" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$DROPIN_ENV"
  set +a
fi

# Clean leftover sandbox netns from prior runs.
for ns in $(ip netns list 2>/dev/null | grep "^sandbox-" | cut -d" " -f1); do
  ip netns delete "$ns" 2>/dev/null || true
done

# The capability-free launcher starts as root, drops to the sandbox UID/GID,
# clears capabilities, and consumes the driver-staged boundary config.
SANDBOX_UID="${OPENSHELL_SANDBOX_UID:-10001}"
SANDBOX_GID="${OPENSHELL_SANDBOX_GID:-10001}"
BOOTSTRAP_SOURCE="${OPENSHELL_SANDBOX_BOOTSTRAP:-/run/.openshell/state/bootstrap/boundary.json}"
STAGED_BOOTSTRAP_DIR="/run/.openshell/state/bootstrap-staged"
install -d -m 0700 -o "$SANDBOX_UID" -g "$SANDBOX_GID" "$STAGED_BOOTSTRAP_DIR"
cp "$(dirname "$BOOTSTRAP_SOURCE")/tls.crt" \
  "$(dirname "$BOOTSTRAP_SOURCE")/tls.key" "$STAGED_BOOTSTRAP_DIR/"
python3 - "$BOOTSTRAP_SOURCE" "$STAGED_BOOTSTRAP_DIR/boundary.json" "$STAGED_BOOTSTRAP_DIR" <<'PY'
import json
import sys

source, destination, stage = sys.argv[1:]
with open(source, encoding="utf-8") as handle:
    config = json.load(handle)


def rewrite_tls_paths(value):
    if isinstance(value, dict):
        if "certificate_chain_path" in value and "private_key_path" in value:
            value["certificate_chain_path"] = stage + "/tls.crt"
            value["private_key_path"] = stage + "/tls.key"
        for child in value.values():
            rewrite_tls_paths(child)
    elif isinstance(value, list):
        for child in value:
            rewrite_tls_paths(child)


rewrite_tls_paths(config)
with open(destination, "w", encoding="utf-8") as handle:
    json.dump(config, handle)
PY
chown -R "$SANDBOX_UID:$SANDBOX_GID" "$STAGED_BOOTSTRAP_DIR"
BOOTSTRAP="$STAGED_BOOTSTRAP_DIR/boundary.json"
exec /opt/openshell/bin/openshell-sandbox launch-capability-free \
  "$SANDBOX_UID" "$SANDBOX_GID" "$BOOTSTRAP"
