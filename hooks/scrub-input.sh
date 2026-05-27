#!/usr/bin/env bash
# Optional PreToolUse pipeline: route tool input through scrubber-proxy
# before the agent executes. Only enabled when PANEL_SCRUB=1.
# Capture-only by default — exits 0 unless scrubber explicitly rejects.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$HERE/lib/common.sh"

[[ "${PANEL_SCRUB:-0}" == "1" ]] || exit 0
[[ -n "${SCRUBBER_URL:-}" ]] || exit 0

INPUT="$(cat)"
RESP=$(curl -fsS --max-time 3 \
  -H "Content-Type: application/json" \
  -X POST "$SCRUBBER_URL/v1/scrub" \
  --data-binary "$INPUT" 2>/dev/null) || exit 0

# If scrubber returns {"action":"block","reason":"..."} → block
if [[ "$(printf '%s' "$RESP" | jq -r '.action // "allow"')" == "block" ]]; then
  reason="$(printf '%s' "$RESP" | jq -r '.reason // "scrubber rejected input"')"
  echo "panel-hooks: $reason" >&2
  exit 2
fi
exit 0
