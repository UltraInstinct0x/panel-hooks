# panel-hooks

Drop-in **Claude Code / OpenCode hooks** that capture every tool call from your AI coding agent, sign them, and ship them to [Panel](https://panel.goku.codes) — the agent observability + scrub platform.

> One `git clone`, one config edit, and every agent action becomes a signed trace in your Panel account. No SDK to import, no code to write.

## Why hooks instead of an SDK?

Agents already emit structured tool-use events. Hooks let us tap that stream **without modifying agent code**. Works identically across:

- Claude Code (`.claude/settings.json`)
- OpenCode (`.opencode/settings.json` or `~/.opencode/settings.json`)
- Any agent runtime that supports the Claude Code hook contract

## What gets captured

Each tool use becomes a Panel **trace**:

| Field | Source |
|---|---|
| `tool_name` | `$CLAUDE_TOOL_NAME` env / `.tool_name` JSON |
| `tool_input` | hook stdin JSON |
| `tool_output` | PostToolUse stdin JSON (when available) |
| `agent` | `panel-hooks/<runtime>` |
| `session_id` | `$CLAUDE_SESSION_ID` |
| `cwd` | `pwd` |

Signed with HMAC-SHA256 using your `PANEL_INGEST_SECRET` and POSTed to `POST /v1/traces`.

## Install

```bash
git clone https://github.com/UltraInstinct0x/panel-hooks ~/.panel-hooks
cd ~/.panel-hooks && ./install.sh
```

The installer:
1. Copies hook scripts to `~/.panel-hooks/hooks/`
2. Merges hook config into your `~/.claude/settings.json` (and/or `~/.opencode/settings.json`)
3. Prompts for `PANEL_INGEST_SECRET` + `PANEL_API_URL` and writes to `~/.panel-hooks/.env`

## Config

```bash
# ~/.panel-hooks/.env
PANEL_API_URL=https://panel.goku.codes
PANEL_INGEST_SECRET=your-hmac-secret-from-panel-dashboard
PANEL_AGENT_ID=claude-code         # or 'opencode', 'codex', etc.
PANEL_SAMPLE_RATE=1.0              # 0.0-1.0, drop traces locally
PANEL_SCRUB=1                      # 1 = route through scrubber-proxy first
PANEL_OFFLINE_QUEUE=~/.panel-hooks/queue   # buffer when offline
```

## Hooks shipped

| Hook | Trigger | Purpose |
|---|---|---|
| `capture-pre.sh` | `PreToolUse:*` | Record tool intent + start time |
| `capture-post.sh` | `PostToolUse:*` | Record tool output + duration → POST trace |
| `capture-stop.sh` | `Stop` | Flush session-level summary |
| `scrub-input.sh` | `PreToolUse:Bash\|Edit\|Write` | Optional: pipe through scrubber-proxy before exec |

## Pool contribution (opt-in)

Set `PANEL_POOL_OPT_IN=1` and your **anonymized** traces feed the public Panel pool — used to train detection models and harden the platform. Tradeoff explained at [panel.goku.codes/pool](https://panel.goku.codes/pool).

## Privacy

- HMAC signing means Panel can prove you sent it, nobody else can forge
- Scrubber-proxy strips emails / phones / API keys / file paths **before** they leave your machine
- Offline queue means losing connectivity never loses traces
- Pool contribution is **opt-in**, off by default

## Develop

```bash
make test           # bash unit tests
make lint           # shellcheck
make demo           # simulate a tool call locally
```

## License

MIT
