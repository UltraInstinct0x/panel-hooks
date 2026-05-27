#!/usr/bin/env bash
# Shared helpers for panel-hooks. Source from each hook.
set -euo pipefail

PANEL_HOOKS_DIR="${PANEL_HOOKS_DIR:-$HOME/.panel-hooks}"
ENV_FILE="$PANEL_HOOKS_DIR/.env"
[[ -f "$ENV_FILE" ]] && set -a && . "$ENV_FILE" && set +a

: "${PANEL_API_URL:?PANEL_API_URL not set in $ENV_FILE}"
: "${PANEL_INGEST_SECRET:?PANEL_INGEST_SECRET not set in $ENV_FILE}"
: "${PANEL_AGENT_ID:=claude-code}"
: "${PANEL_SAMPLE_RATE:=1.0}"
: "${PANEL_OFFLINE_QUEUE:=$PANEL_HOOKS_DIR/queue}"
: "${PANEL_POOL_OPT_IN:=0}"

mkdir -p "$PANEL_OFFLINE_QUEUE"

# Hooks MUST NOT break the agent. Wrap risky work and always exit 0
# unless we explicitly want to block (we don't — capture-only).
panel_safe() {
  "$@" 2>>"$PANEL_HOOKS_DIR/queue/error.log" || true
}

# Sample gate: returns 0 (keep) / 1 (drop) based on PANEL_SAMPLE_RATE.
panel_sample() {
  awk -v r="$PANEL_SAMPLE_RATE" 'BEGIN{srand(); exit !(rand() < r)}'
}

# HMAC-SHA256 over exact bytes — must match server signer.
panel_sign() {
  local body="$1"
  printf '%s' "$body" \
    | openssl dgst -sha256 -hmac "$PANEL_INGEST_SECRET" -binary \
    | xxd -p -c 256
}

# POST a trace body. Queues to disk on failure for later flush.
panel_post() {
  local body="$1"
  local sig; sig="$(panel_sign "$body")"
  local ts; ts="$(date +%s)"

  if ! curl -fsS --max-time 5 \
        -H "Content-Type: application/json" \
        -H "X-Panel-Agent: $PANEL_AGENT_ID" \
        -H "X-Panel-Timestamp: $ts" \
        -H "X-Panel-Signature: sha256=$sig" \
        -H "X-Panel-Pool: $PANEL_POOL_OPT_IN" \
        -X POST "$PANEL_API_URL/v1/traces" \
        --data-binary "$body" \
        -o /dev/null; then
    # Queue for later
    local qfile="$PANEL_OFFLINE_QUEUE/$(date +%s%N).json"
    printf '%s' "$body" > "$qfile"
  fi
}

# Pull stdin JSON safely (jq with default).
panel_jq() {
  jq -r "$1 // empty" 2>/dev/null || true
}
