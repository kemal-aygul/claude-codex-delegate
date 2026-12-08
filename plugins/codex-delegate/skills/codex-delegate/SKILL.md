---
name: codex-delegate
description: Delegate a bounded task from Claude Code to an OpenAI GPT model (GPT-6.2 Sol, GPT-6.1 Terra, GPT-6 Luna, or on explicit request GPT-6.2 Astra) through the official Codex CLI bundled with the Windows Codex desktop app, using the user's ChatGPT plan quota. Use when the user asks for ChatGPT, GPT, Codex, or OpenAI as a subagent or second opinion. Not for confidential content.
---

# Delegating to GPT models through the Codex CLI

The bridge script is `${CLAUDE_PLUGIN_ROOT}/scripts/codex-run.ps1`. It runs the official
`codex.exe` bundled with the Microsoft Store `OpenAI.Codex` desktop app (no npm copy) under
an isolated home (`%USERPROFILE%\.codex-claude`, overridable via `CODEX_DELEGATE_HOME`), where
plugins, MCP servers, hooks, sub-agents, browser, computer use, image generation, and web
search are disabled by default. Default sandbox: `read-only`; never prompts.

For background delegation, the plugin also ships two wrapper subagents: `gpt-sol` (default)
and `gpt-astra` (explicit user request only).

## Call

Write the brief to a UTF-8 file, then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/codex-run.ps1" -PromptFile <brief.md> -OutFile <result.md> -Cwd <project> -Model gpt-6.2-sol -Effort high
```

- `-Write`: uses Codex's `workspace-write` sandbox rooted at `-Cwd` (Codex may also allow
  its own temp folders; only when the task must modify files inside `-Cwd`; never
  `danger-full-access`).
- `-WebSearch`: enables OpenAI's hosted web search for that single call (`web_search="live"`);
  the config default stays `disabled`. Use only for tasks that need the web (current versions,
  documentation, literature). Search queries leave the machine, so never combine with
  confidential or sealed content, and instruct GPT not to include project text in queries.
  Shell commands remain without network access either way.
- `-Resume <session>`: continues an earlier run (follow-ups or after a timeout). The session
  id is printed in the script's report.
- `-TimeoutSec`: default `540` s so a foreground shell tool call (timeout `600000` ms) always
  outlives it. Values up to `1800` s are allowed only when running in the background
  (`run_in_background`). Never let the tool call end before the script: an orphaned `codex.exe`
  would keep the run lock.
- Output: the script prints `exit`, `session`, `usage`, any errors, the output file path, and
  the events log path. Read the output file with targeted reads; never paste it whole.
- Exit codes: `0` ok, `1` = PowerShell parameter error (invalid/missing parameter) or
  `codex.exe` exit code 1, `2` = script validation error / `codex.exe` not found, `3` = another
  run active (one at a time), `4` = timeout (resume with `-Resume <session>`), other = `codex.exe`
  exit code.

## Quota

`${CLAUDE_PLUGIN_ROOT}/scripts/gpt-quota.ps1` prints the last known 5-hour and weekly usage
of the delegation account from the newest session log (no model call, no quota used).
If your setup routes work by quota, call `${CLAUDE_PLUGIN_ROOT}/scripts/gpt-quota.ps1` to
read the last known GPT limits before choosing a route.

## Models (Artificial Analysis v5.0.2, 2026-12-03; sources in references/benchmarks-2026-12-03.md)

| Model | AA index (max) | AA cost / time per task | Use for |
|---|---|---|---|
| `gpt-6.2-sol` | 57 | $1.01 / 11.2 min | **Default everyday GPT route:** `medium` for routine tasks, `high` for demanding or hard tasks and second opinions |
| `gpt-6.1-terra` | 51 | $0.96 / 17.5 min | Cheap bulk work |
| `gpt-6-luna` | 28 | $0.15 / 8.8 min | Trivial lookups, formatting, smoke tests |
| `gpt-6.2-astra` | 62 | $4.00 / 17.7 min | **Expensive — burns quota fast** (Plus estimate ~5-45 msgs/5 h for GPT-6 Astra): use **only** when the user explicitly asks for it; never select automatically or as a fallback |

Always pass `-Effort` (some models default to `low`). Levels: `low`, `medium`, `high`, `xhigh`,
`max`. Start at `medium`; use `high` or `xhigh` for hard reasoning. Only the user runs
`${CLAUDE_PLUGIN_ROOT}/scripts/codex-claude.ps1 login` or `logout`; the agent never does.

## Brief

GPT sees none of this conversation. State the goal, `cwd`, files, expected output format, and
what done looks like. Ask for a short report (at most ~5 lines) and long content in the output
file. Pass file paths rather than pasted content. Include: `Do not delegate further.`

## Safety and OpenAI rules (keep the account safe)

Sources: OpenAI Terms of Use, Usage Policies (2026-11-20), and Codex documentation.

- Official, unmodified bundled Codex CLI only. Never use a proxy or token router; never read,
  copy, or print `auth.json` tokens; never reuse credentials in other software.
- Real agent tasks only; never loop short tool-free prompts as a raw model API substitute.
- One GPT run at a time (enforced by run lock, exit `3` busy); no fan-out, no cron or scheduled
  runs. On a usage-limit error, do not retry automatically; stop and report the reset time if shown.
- Only for the user's own work on this machine; no account sharing.
- Never use GPT output as training data, labels, scores, or rewards for any model.
- Never send confidential or sealed content (it goes to OpenAI); users should review their
  ChatGPT Data Controls before sending project material.
- Quota comes from the ChatGPT account signed in under the isolated home
  (`%USERPROFILE%\.codex-claude`, or `CODEX_DELEGATE_HOME`). Never switch, rotate, or pool
  accounts to bypass a limit, and never read or use the desktop app's `~/.codex` login.
  Check live usage at chatgpt.com (Settings -> Usage); `/status` does not work in `codex exec`.
- Only the user runs sign-in or sign-out (`codex-claude.ps1 login/logout`).
- Read-only sandbox by default; `-Write` uses Codex's `workspace-write` sandbox rooted at
  `-Cwd` (Codex may also allow its own temp folders); web search off unless `-WebSearch`.

## Keeping the user informed

Give a one-line notice before starting (model/effort, task, output file, expected duration),
a one-line summary after finishing (done/partial/failed, duration, output file, check), and
report problems immediately.

## Isolation notes

- `read-only` blocks writes ("Access ... denied"); `-Write` uses Codex's `workspace-write`
  sandbox rooted at `-Cwd` (Codex may also allow its own temp folders).
- Sessions and logs stay in the isolated home (`%USERPROFILE%\.codex-claude` or
  `CODEX_DELEGATE_HOME`), never in the desktop app's `~/.codex`. Call log:
  `claude-logs\calls.log`, with per-run `*-events.jsonl` and `*-stderr.txt` files next to it.
- Sub-agents are disabled by `[agents] enabled = false` together with
  `[features] multi_agent_v2 = { enabled = false, max_concurrent_threads_per_session = 1 }`
  as a second guard (`multi_agent_v2` must stay disabled for `agents.enabled` to apply).
  `codex-run.ps1` warns if a run uses `spawn_agent` anyway.
- `code_mode_host = false` breaks command execution; leave it enabled.
- Built-in `image_generation` is disabled by default in `templates/config.toml`.
- Codex's own bundled system skills still load; plugins and MCP servers are absent. The
  read-only sandbox has no network for shell commands; web search stays `disabled` unless
  `-WebSearch` is passed.
- Sandbox helpers (`codex-windows-sandbox-setup.exe`, `codex-command-runner.exe`) are found
  because the scripts prepend the app package's `app\resources` folder to `PATH`.

## Related commands

- `/codex-delegate:codex-check`: end-to-end check (prerequisites, `codex doctor`, quota, one
  small real call; add `-Isolation` for sandbox and sub-agent guard rail verification). Run it
  after a Codex desktop app update.
- `/codex-delegate:codex-setup`: checks requirements, configures the isolated home from
  `templates/config.toml` following `REQUIREMENTS.md`, guides user sign-in, and runs
  `/codex-delegate:codex-check`.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `Not logged in` | User runs `${CLAUDE_PLUGIN_ROOT}/scripts/codex-claude.ps1` with `login` in their own terminal (substituting the installed plugin path for `${CLAUDE_PLUGIN_ROOT}`) and signs in. |
| `OpenAI.Codex desktop app is not installed` | Install or repair the official Codex desktop app (`OpenAI.Codex`) from the Microsoft Store. |
| Model rejected | Run `${CLAUDE_PLUGIN_ROOT}/scripts/codex-prereqs.ps1` (the `models` line reads `models_cache.json` in the isolated home); update `$allowed` in `codex-run.ps1` and `codex-prereqs.ps1` if OpenAI changed model slugs. |
| Usage limit | Stop; do not retry; report the reset time if shown. |
