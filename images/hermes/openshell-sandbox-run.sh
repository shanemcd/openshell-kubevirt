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
cp "$BOOTSTRAP_SOURCE" "$(dirname "$BOOTSTRAP_SOURCE")/tls.crt" \
  "$(dirname "$BOOTSTRAP_SOURCE")/tls.key" "$STAGED_BOOTSTRAP_DIR/"
chown -R "$SANDBOX_UID:$SANDBOX_GID" "$STAGED_BOOTSTRAP_DIR"
BOOTSTRAP="$STAGED_BOOTSTRAP_DIR/boundary.json"
exec /opt/openshell/bin/openshell-sandbox launch-capability-free \
  "$SANDBOX_UID" "$SANDBOX_GID" "$BOOTSTRAP"
