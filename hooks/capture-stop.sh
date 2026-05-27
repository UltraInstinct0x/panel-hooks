#!/usr/bin/env bash
# Stop: emit session-end marker + flush offline queue.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$HERE/lib/common.sh"

INPUT="$(cat || true)"
SESSION_ID="${CLAUDE_SESSION_ID:-${OPENCODE_SESSION_ID:-unknown}}"
TS="$(date +%s%N)"

BODY=$(jq -cn \
  --arg session "$SESSION_ID" \
  --arg agent "$PANEL_AGENT_ID" \
  --arg cwd "$PWD" \
  --argjson ts "$TS" \
  '{phase:"stop", session_id:$session, agent_id:$agent, cwd:$cwd, ts_ns:$ts}')

panel_safe panel_post "$BODY"

# Flush any queued offline traces (best-effort, batch of 50)
count=0
for qfile in "$PANEL_OFFLINE_QUEUE"/*.json; do
  [[ -f "$qfile" ]] || break
  (( count++ > 50 )) && break
  body="$(cat "$qfile")"
  if panel_post "$body" 2>/dev/null; then
    rm -f "$qfile"
  fi
done

exit 0
