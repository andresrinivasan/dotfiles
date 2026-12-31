# Claude Code global config

Global (user-scope) Claude Code configuration. Claude Code reads `~/.claude/`, so these files
are symlinked into place rather than copied, so edit them here.

## Install on a new machine

```sh
mkdir -p ~/.claude/themes ~/.claude/plugins

ln -s ~/repos/dotfiles/claude/CLAUDE.md      ~/.claude/CLAUDE.md
ln -s ~/repos/dotfiles/claude/settings.json  ~/.claude/settings.json
ln -s ~/repos/dotfiles/claude/hooks          ~/.claude/hooks
ln -s ~/repos/dotfiles/claude/themes/catppuccin-latte.json \
      ~/.claude/themes/catppuccin-latte.json

claude plugin marketplace add anthropics/claude-plugins-official
```

`hooks/` is linked as a whole directory, so new hooks need no extra link.

The marketplace is registered by command rather than by a tracked file. See
[`plugins/`](#deliberately-not-tracked) below for why.

## What's here

| Path | Notes |
|---|---|
| `CLAUDE.md` | Global instructions: read-only-command policy, AWS credential arrangement (aws-sso-cli), `uv`/`httpie` preferences |
| `settings.json` | Bedrock env, theme, permission `allow` and `ask` lists, `PreToolUse` hooks |
| `hooks/` | Hook scripts referenced by `settings.json` |
| `themes/` | `settings.json` sets `theme: custom:catppuccin-latte`; without this file the setting dangles |

### Hooks

| Hook | Matches | Does | On hook failure |
|---|---|---|---|
| `block-venv-exec.py` | `Bash` | Denies running `.venv/bin/*` directly; use `uv run` | Fails open (call proceeds) |
| `aws-mcp-readonly-gate.py` | `mcp__aws-mcp__aws___run_script`, `mcp__aws-mcp__aws___call_aws` | Allows a call only if every AWS operation is Describe/Get/List/Lookup/BatchGet/Search; otherwise forces a prompt, auto mode included | `onFailure: block` (call is stopped) |
| `webfetch-destination-gate.py` | `WebFetch` | Allows a fetch only if the host is exactly on its allowlist; otherwise forces a prompt, auto mode included | `onFailure: block` (call is stopped) |

`aws-mcp-readonly-gate.py` exists because the `Bash(aws ...)` rules in `ask` never see the AWS
MCP tools. It reads `run_script` code with `ast` and treats anything it cannot prove read-only
(computed operation names, `**kwargs`, aliasing `call_boto3`, `getattr`/`eval`, non-search
`aws_mcp` helpers) as needing approval. It catches honest mistakes; it is not a security
boundary. `onFailure` needs Claude Code v2.1.295 or later; older versions ignore it and fail
open.

Every hook script must stay executable (`chmod +x`). `settings.json` invokes them via `python3`, so
a lost mode bit is a confusing rather than obvious failure.

The hooks and the settings that reference them must move together. `settings.json` calls each
hook by path (`python3 ~/.claude/hooks/<name>.py`). A missing `block-venv-exec.py` silently
stops guarding; a missing `aws-mcp-readonly-gate.py` blocks every AWS MCP call; a missing
`webfetch-destination-gate.py` blocks every WebFetch.

## Skills: not tracked here, and shouldn't be

`~/.claude/skills/` holds only two symlinks into other repos:

```sh
ln -s ~/repos/isv-skills/tines-story-to-typescript ~/.claude/skills/tines-story-to-typescript
ln -s ~/.agents/skills/aikido-device-protection ~/.claude/skills/aikido-device-protection
```

The 18 local `aws-*` skill copies were deleted on 2026-12-05. They had not been refreshed since
they were installed on 2026-08-18, so nothing was keeping them current. Their descriptions
loaded into every session, and the `aws-mcp` server's `aws___retrieve_skill` tool serves the
same content on demand. One of them, `signing-in-to-aws`, also told Claude to run `aws login` on
expired credentials, which contradicts the credential setup in `CLAUDE.md`. Do not reinstall them. If they
reappear on their own, something is installing them, so find out what.

## `~/.claude.json`: not tracked

That file is ~34 KB of mutable state (`numStartups`, `tipsHistory`, `userID`, per-project
history) that rewrites itself constantly, so it is deliberately absent. The only part worth
re-creating by hand is the MCP server list:

- **`aws-mcp`**: stdio, `uvx` running `mcp-proxy-for-aws`, pinned to `--profile sandbox`.
  That pin decides which AWS account every `mcp__aws-mcp__*` call hits; the proxy reads its
  args only at launch, so changing it needs a Claude Code restart.
- **`se_demo_3b`** is no longer user-scoped. It was removed on 2026-12-05 because its
  instructions and about 90 tools loaded into every session. When doing 3B work, add it to that
  project only: `command claude mcp add --scope local --transport http se_demo_3b
  <3B tenant URL>/mcp` (authorization is interactive OAuth).

Re-add with `command claude mcp add ...`. Note the `command` prefix, since `claude` is a shell
function in `zshrc` that forwards to a new terminal window and returns no output.

To put a server's config under version control properly, prefer `--scope project`, which writes
a `.mcp.json` in the repo that needs it. A copy of the config in this repo would be inert:
nothing compares it against the live file.

## Deliberately not tracked

Machine-local state and churn under `~/.claude/`:

```
projects/   sessions/   history.jsonl   shell-snapshots/   file-history/   cache/
ide/        daemon/     daemon.log      jobs/              session-env/    backups/
paste-cache/            mcp-needs-auth-cache.json          plugins/
```

The whole `plugins/` tree is Claude Code's own state. `plugins/marketplaces/` is a git clone of
the marketplace, and `plugins/known_marketplaces.json` is the generated index over it. Claude
Code stamps `lastUpdated` on every marketplace refresh, and the `installLocation` inside it is an
absolute path valid only on this account. Its one durable fact is *which* marketplaces are
registered, and that is reproduced by the `claude plugin marketplace add` in the install steps
above. `claude plugin marketplace list` shows the current set.

If a **private or third-party** marketplace is ever added, record its source here as another
`marketplace add` line. The URL is real configuration, unlike the generated file around it.

Also `claude_desktop_config.json`, which is already a symlink into
`~/Library/Application Support/Claude/` and owned by the desktop app.

`settings.local.json` is gitignored on purpose. It is the per-machine override layer.

Track `agents/`, `commands/` and `keybindings.json` here as soon as they exist; they are
hand-authored like the hooks.
