#!/usr/bin/env bash
# Minimal hook tests — exit 0 means green.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Fake env
export PANEL_HOOKS_DIR="$TMP"
mkdir -p "$TMP/queue"
cat > "$TMP/.env" <<EOF
PANEL_API_URL=http://127.0.0.1:1
PANEL_INGEST_SECRET=test-secret
PANEL_AGENT_ID=test
PANEL_SAMPLE_RATE=1.0
PANEL_OFFLINE_QUEUE=$TMP/queue
EOF

fail=0
assert() { if eval "$2"; then echo "  ✓ $1"; else echo "  ✗ $1"; fail=1; fi; }

echo "== capture-pre.sh"
echo '{"tool_name":"Bash","tool_input":{"command":"ls"}}' \
  | bash "$ROOT/hooks/capture-pre.sh" >/dev/null
assert "queued one trace on POST failure" "[[ \$(ls $TMP/queue/*.json 2>/dev/null | wc -l) -ge 1 ]]"

echo "== capture-post.sh"
echo '{"tool_name":"Bash","tool_input":{"command":"ls"},"tool_response":{"output":"a\nb"}}' \
  | bash "$ROOT/hooks/capture-post.sh" >/dev/null
assert "post hook queues trace" "[[ \$(ls $TMP/queue/*.json 2>/dev/null | wc -l) -ge 2 ]]"

echo "== HMAC determinism"
. "$ROOT/lib/common.sh"
sig1="$(panel_sign 'hello')"
sig2="$(panel_sign 'hello')"
assert "same input -> same signature" "[[ '$sig1' == '$sig2' ]]"
assert "signature is 64 hex chars" "[[ ${#sig1} -eq 64 ]]"

echo
if [[ $fail -eq 0 ]]; then echo "all green"; else echo "FAILED"; exit 1; fi
