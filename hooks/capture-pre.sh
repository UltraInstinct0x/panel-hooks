#!/usr/bin/env bash
# PreToolUse: record tool intent. Always exits 0 (capture-only, never block).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$HERE/lib/common.sh"

panel_sample || exit 0

INPUT="$(cat)"
TOOL_NAME="$(printf '%s' "$INPUT" | panel_jq '.tool_name')"
SESSION_ID="${CLAUDE_SESSION_ID:-${OPENCODE_SESSION_ID:-unknown}}"
TS="$(date +%s%N)"

# Stash start time so post hook can compute duration
STASH="$PANEL_HOOKS_DIR/queue/.pending-$SESSION_ID-$TOOL_NAME"
printf '%s' "$TS" > "$STASH" 2>/dev/null || true

BODY=$(jq -cn \
  --arg session "$SESSION_ID" \
  --arg agent "$PANEL_AGENT_ID" \
  --arg tool "$TOOL_NAME" \
  --arg cwd "$PWD" \
  --argjson ts "$TS" \
  --argjson input "$(printf '%s' "$INPUT" | jq '.tool_input // {}')" \
  '{phase:"pre", session_id:$session, agent_id:$agent, tool_name:$tool, cwd:$cwd, ts_ns:$ts, tool_input:$input}')

panel_safe panel_post "$BODY"
exit 0
