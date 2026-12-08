# claude-codex-delegate

Unofficial [Claude Code](https://claude.com/claude-code) plugin and marketplace for delegating bounded tasks to OpenAI GPT models through the official Codex CLI bundled with the Windows Codex desktop app.

> **Disclaimer:** This project is unofficial and is **not affiliated with, sponsored by, or endorsed by OpenAI or Anthropic**. Every user signs in with their own ChatGPT account; usage counts against your own ChatGPT plan quota, and you are responsible for complying with OpenAI's Terms of Use and Usage Policies.

## What's inside

| Part | What it does |
|---|---|
| Skill `codex-delegate` | Teaches Claude when and how to delegate bounded tasks to GPT models, choose models/effort, and follow safety rules |
| Subagent `gpt-sol` | Background wrapper for **GPT-6.2 Sol** (everyday default route) |
| Subagent `gpt-astra` | Background wrapper for **GPT-6.2 Astra** (expensive — only when you explicitly ask for it) |
| Command `/codex-delegate:codex-setup` | Checks prerequisites, initializes the isolated config after your confirmation, and guides your sign-in |
| Command `/codex-delegate:codex-check` | Verifies the bridge end to end with `codex doctor`, quota check, and a small real GPT call (with optional `-Isolation` test) |
| PowerShell scripts (`scripts/`) | Locked single-run runner (`codex-run.ps1`), sign-in helper (`codex-claude.ps1`), prerequisite checker (`codex-prereqs.ps1`), smoke test (`codex-smoke.ps1`), and quota reader (`gpt-quota.ps1`) |
| Start-up hook (`hooks/hooks.json`) | Runs `codex-prereqs.ps1 -Quick` at Claude Code startup; silent when ready, reports missing prerequisites otherwise |

## Requirements

Full checklist and rules: [REQUIREMENTS.md](plugins/codex-delegate/REQUIREMENTS.md). In short:

1. **Windows 10/11** and **Windows PowerShell 5.1**
2. **Claude Code** (with plugin support) and **Git**
3. **Official Codex desktop app (`OpenAI.Codex`) from the Microsoft Store** — supplies the bundled `codex.exe` and Windows sandbox helpers (no npm copy is used)
4. **A ChatGPT plan with Codex access**, signed in under the isolated Codex home by **you** in your own terminal

## Install

**Easiest:** paste the prompt from [INSTALL-PROMPT.md](INSTALL-PROMPT.md) into a new Claude Code session. Claude installs the plugin, checks prerequisites, configures the isolated home after you confirm, and walks you through sign-in.

**Manual (in Claude Code):**

```text
/plugin marketplace add kemal-aygul/claude-codex-delegate
/plugin install codex-delegate@codex-delegate
/codex-delegate:codex-setup
```

### Sign-in (user only)

Agents never run sign-in or read credentials. When `/codex-delegate:codex-setup` asks you to sign in, run this command in your own PowerShell terminal (substituting your installed plugin directory, typically `%USERPROFILE%\.claude\plugins\cache\codex-delegate\codex-delegate\<version>`):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<plugin-root>\scripts\codex-claude.ps1" login
```

Complete the browser sign-in with your own ChatGPT account, then restart Claude Code so the bundled subagents (`gpt-sol`, `gpt-astra`) and start-up hook load, and verify with:

```text
/codex-delegate:codex-check
```

## Commands and usage

- `/codex-delegate:codex-setup` — inspect prerequisites, create/verify the isolated `config.toml` after confirmation, and guide sign-in.
- `/codex-delegate:codex-check` — run `codex-prereqs.ps1`, `codex-smoke.ps1` (add `-Isolation` after desktop app updates to test read-only blocking and sub-agent blocking), and `gpt-quota.ps1`.

In normal conversation, just ask Claude, for example:
- "Ask GPT (Sol, high effort) for a second opinion on this design."
- "Have GPT-6.2 Sol review this file and write its findings to `review.md`."
- "Check my last known GPT quota."
- "Run `/codex-delegate:codex-check` with isolation checks."

## Models

Benchmark figures come from [Artificial Analysis Intelligence Index v5.0.2](https://artificialanalysis.ai/leaderboards/models) (collected 2026-12-03; full breakdown and sources in [benchmarks-2026-12-03.md](plugins/codex-delegate/skills/codex-delegate/references/benchmarks-2026-12-03.md)):

| Model | AA index (max) | AA cost / time per task | Recommended use |
|---|---|---|---|
| `gpt-6.2-sol` | 57 | $1.01 / 11.2 min | **Everyday default:** `medium` for routine tasks, `high` for demanding work and second opinions |
| `gpt-6.1-terra` | 51 | $0.96 / 17.5 min | Cheap bulk work |
| `gpt-6-luna` | 28 | $0.15 / 8.8 min | Trivial lookups, formatting, and smoke checks |
| `gpt-6.2-astra` | 62 | $4.00 / 17.7 min | **Expensive — burns quota fast:** use **only** when explicitly requested; never automatic or fallback |

## Scripts and parameters

All scripts live in `plugins/codex-delegate/scripts/` and use `$PSScriptRoot` to locate sibling scripts and templates.

### `codex-run.ps1`

Runs one bounded Codex task with locking, isolation, logging, and timeout protection:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<plugin-root>\scripts\codex-run.ps1" `
  -PromptFile <brief.md> -OutFile <result.md> -Cwd <project> `
  [-Model gpt-6.2-sol] [-Effort medium] [-Write] [-WebSearch] [-Resume <session-id>] [-TimeoutSec 540]
```

| Parameter | Required | Default | Description |
|---|---|---|---|
| `-PromptFile` | Yes | — | Path to UTF-8 brief file (passed on stdin to `codex exec`) |
| `-OutFile` | Yes | — | Path where Codex writes its final response |
| `-Cwd` | Yes | — | Working directory for the Codex run |
| `-Model` | No | `gpt-6.2-sol` | One of `gpt-6.2-sol`, `gpt-6.1-terra`, `gpt-6-luna`, `gpt-6.2-astra` |
| `-Effort` | No | `medium` | Reasoning effort: `low`, `medium`, `high`, `xhigh`, or `max` |
| `-Write` | No | Off (`read-only`) | Switch enabling Codex's `workspace-write` sandbox rooted at `-Cwd` (Codex may also allow its own temp folders; never `danger-full-access`) |
| `-WebSearch` | No | Off (`disabled`) | Switch enabling OpenAI hosted web search (`web_search="live"`) for this single call; shell commands remain offline |
| `-Resume` | No | — | Session ID from an earlier run to continue or recover from a timeout |
| `-TimeoutSec` | No | `540` | Timeout in seconds (`30`–`1800`); keep `540` for foreground calls (600 s tool limit), up to `1800` only in background runs |

Exit codes: `0` ok, `1` = PowerShell parameter error (invalid/missing parameter) or `codex.exe` exit code 1, `2` = script validation error / `codex.exe` not found, `3` = another run active, `4` = timeout (resumable via `-Resume`), other = `codex.exe` exit code.

### Other scripts

- `codex-claude.ps1 <login | login status | logout>` — restricted sign-in helper for the isolated Codex home (user-run only).
- `codex-prereqs.ps1 [-Quick]` — checks the Store app, bundled CLI, sandbox helpers, isolated `config.toml`, environment variables, plugin files, third-party routers, run lock, and (in full mode) sign-in, `codex doctor`, offered models, and last known quota.
- `codex-smoke.ps1 [-Isolation] [-Model gpt-6-luna]` — runs a small verification call (`CODEX_OK 391`), plus optional read/write-block/sub-agent isolation checks.
- `gpt-quota.ps1` — reads the last known 5-hour and weekly rate-limit figures from the newest session log in the isolated home (no model call, no quota used).

### Customizing the isolated Codex home

By default, the bridge stores its isolated `CODEX_HOME` at `%USERPROFILE%\.codex-claude`, completely separate from the desktop app's `%USERPROFILE%\.codex`. Set the `CODEX_DELEGATE_HOME` environment variable to override that directory across all scripts.

## Safety guard rails & terms of use

This plugin is built to keep usage bounded, auditable, and aligned with OpenAI's Terms of Use and Usage Policies:

- **Official bundled CLI only:** `codex-prereqs.ps1` verifies the Microsoft Store publisher (`2p2nqsd0c76g0`) and `Store` signature, while `codex-run.ps1` locates `codex.exe` inside the `OpenAI.Codex` package (`Get-AppxPackage`); run `/codex-delegate:codex-check` after app updates. No npm packages, proxies, or token routers.
- **Isolated home:** runs under `%USERPROFILE%\.codex-claude` (or `CODEX_DELEGATE_HOME`) with plugins, MCP servers, hooks, sub-agents, browser/computer use, image generation, and web search disabled by default.
- **One run at a time:** enforces an atomic PID lock (`claude-run.lock`, exit `3` when busy); no parallel fan-out or scheduled/cron loops.
- **No automatic retries:** never retries on usage limits, timeouts, or errors.
- **Credential safety:** agents never run `login`/`logout`, and never read, copy, print, or reuse `auth.json` tokens. Never switch, rotate, or pool accounts to get past usage limits.
- **Least privilege:** `read-only` sandbox by default; `-Write` uses Codex's `workspace-write` sandbox rooted at `-Cwd` (Codex may also allow its own temp folders); web search is disabled unless `-WebSearch` is explicitly passed; shell commands have no network access.
- **Confidentiality:** never send confidential or sealed material (it is sent to OpenAI). Review your ChatGPT Data Controls before sending project files.

This summary is not legal advice; OpenAI's official Terms of Use and Usage Policies govern your usage.

## Update / remove

Update, then restart Claude Code so the new version loads:

```text
/plugin marketplace update codex-delegate
/plugin update codex-delegate@codex-delegate
```

Remove:

```text
/plugin uninstall codex-delegate@codex-delegate
```

## Changes

See [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE)
