#!/usr/bin/env bash
# PostToolUse: record tool output + duration. Always exits 0.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$HERE/lib/common.sh"

panel_sample || exit 0

INPUT="$(cat)"
TOOL_NAME="$(printf '%s' "$INPUT" | panel_jq '.tool_name')"
SESSION_ID="${CLAUDE_SESSION_ID:-${OPENCODE_SESSION_ID:-unknown}}"
TS="$(date +%s%N)"

STASH="$PANEL_HOOKS_DIR/queue/.pending-$SESSION_ID-$TOOL_NAME"
START_TS=0
if [[ -f "$STASH" ]]; then
  START_TS="$(cat "$STASH")"
  rm -f "$STASH"
fi
DURATION_NS=$((TS - START_TS))

BODY=$(jq -cn \
  --arg session "$SESSION_ID" \
  --arg agent "$PANEL_AGENT_ID" \
  --arg tool "$TOOL_NAME" \
  --arg cwd "$PWD" \
  --argjson ts "$TS" \
  --argjson duration "$DURATION_NS" \
  --argjson input "$(printf '%s' "$INPUT" | jq '.tool_input // {}')" \
  --argjson output "$(printf '%s' "$INPUT" | jq '.tool_response // .tool_output // {}')" \
  '{phase:"post", session_id:$session, agent_id:$agent, tool_name:$tool, cwd:$cwd, ts_ns:$ts, duration_ns:$duration, tool_input:$input, tool_output:$output}')

panel_safe panel_post "$BODY"
exit 0
