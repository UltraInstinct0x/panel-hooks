#!/usr/bin/env bash
# panel-hooks installer
# Idempotent: re-runs are safe.
set -euo pipefail

PANEL_HOOKS_DIR="${PANEL_HOOKS_DIR:-$HOME/.panel-hooks}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> panel-hooks installer"
echo "    Source:  $SCRIPT_DIR"
echo "    Target:  $PANEL_HOOKS_DIR"

# 1. Sync scripts into target
mkdir -p "$PANEL_HOOKS_DIR/hooks" "$PANEL_HOOKS_DIR/lib" "$PANEL_HOOKS_DIR/queue"
cp -f "$SCRIPT_DIR/hooks/"*.sh "$PANEL_HOOKS_DIR/hooks/"
cp -f "$SCRIPT_DIR/lib/"*.sh "$PANEL_HOOKS_DIR/lib/"
chmod +x "$PANEL_HOOKS_DIR/hooks/"*.sh "$PANEL_HOOKS_DIR/lib/"*.sh

# 2. .env prompt (only if missing)
ENV_FILE="$PANEL_HOOKS_DIR/.env"
if [[ ! -f "$ENV_FILE" ]]; then
  echo
  read -r -p "Panel API URL [https://panel.goku.codes]: " PANEL_API_URL
  PANEL_API_URL="${PANEL_API_URL:-https://panel.goku.codes}"
  read -r -s -p "Panel ingest secret (HMAC): " PANEL_INGEST_SECRET; echo
  read -r -p "Agent ID [claude-code]: " PANEL_AGENT_ID
  PANEL_AGENT_ID="${PANEL_AGENT_ID:-claude-code}"
  cat > "$ENV_FILE" <<EOF
PANEL_API_URL=$PANEL_API_URL
PANEL_INGEST_SECRET=$PANEL_INGEST_SECRET
PANEL_AGENT_ID=$PANEL_AGENT_ID
PANEL_SAMPLE_RATE=1.0
PANEL_SCRUB=0
PANEL_POOL_OPT_IN=0
PANEL_OFFLINE_QUEUE=$PANEL_HOOKS_DIR/queue
EOF
  chmod 600 "$ENV_FILE"
  echo "    Wrote $ENV_FILE"
else
  echo "    Found existing $ENV_FILE (leaving unchanged)"
fi

# 3. Merge into Claude Code settings (if installed)
merge_settings() {
  local settings_file="$1"
  local runtime="$2"
  mkdir -p "$(dirname "$settings_file")"
  [[ -f "$settings_file" ]] || echo '{}' > "$settings_file"

  python3 - "$settings_file" "$PANEL_HOOKS_DIR" "$runtime" <<'PY'
import json, sys, pathlib
path, hooks_dir, runtime = sys.argv[1], sys.argv[2], sys.argv[3]
p = pathlib.Path(path)
data = json.loads(p.read_text() or '{}')
hooks = data.setdefault("hooks", {})

def add(trigger, matcher, script):
    bucket = hooks.setdefault(trigger, [])
    for entry in bucket:
        if entry.get("matcher") == matcher:
            cmds = entry.setdefault("hooks", [])
            if not any(h.get("command", "").endswith(script) for h in cmds):
                cmds.append({"type": "command", "command": f"{hooks_dir}/hooks/{script}"})
            return
    bucket.append({
        "matcher": matcher,
        "hooks": [{"type": "command", "command": f"{hooks_dir}/hooks/{script}"}],
    })

add("PreToolUse",  "*", "capture-pre.sh")
add("PostToolUse", "*", "capture-post.sh")
add("Stop",        "*", "capture-stop.sh")

p.write_text(json.dumps(data, indent=2) + "\n")
print(f"    Merged hooks into {path} ({runtime})")
PY
}

CLAUDE_SETTINGS="$HOME/.claude/settings.json"
OPENCODE_SETTINGS="$HOME/.opencode/settings.json"

if command -v claude >/dev/null 2>&1 || [[ -d "$HOME/.claude" ]]; then
  merge_settings "$CLAUDE_SETTINGS" "claude-code"
fi
if command -v opencode >/dev/null 2>&1 || [[ -d "$HOME/.opencode" ]]; then
  merge_settings "$OPENCODE_SETTINGS" "opencode"
fi

# 4. Smoke test
echo
echo "==> Smoke test"
echo '{"tool_name":"Bash","tool_input":{"command":"echo hi"}}' \
  | "$PANEL_HOOKS_DIR/hooks/capture-pre.sh" || echo "    (pre hook returned non-zero — check $PANEL_HOOKS_DIR/install.log)"

echo
echo "✓ Installed. Restart your agent CLI to pick up new hooks."
echo "  Logs:   $PANEL_HOOKS_DIR/queue/"
echo "  Edit:   $ENV_FILE"
