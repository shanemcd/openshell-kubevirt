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
BOOTSTRAP="${OPENSHELL_SANDBOX_BOOTSTRAP:-/run/.openshell/state/bootstrap/boundary.json}"
exec /opt/openshell/bin/openshell-sandbox launch-capability-free \
  "$SANDBOX_UID" "$SANDBOX_GID" "$BOOTSTRAP"
