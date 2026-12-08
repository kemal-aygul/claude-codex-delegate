# codex-delegate: requirements

Everything the `codex-delegate` plugin needs, in setup order. `/codex-delegate:codex-setup`
reads this file, checks each item with `${CLAUDE_PLUGIN_ROOT}/scripts/codex-prereqs.ps1`,
and configures what is missing after the user confirms. `/codex-delegate:codex-check` runs
the prerequisite check plus one small real GPT call.

| # | Requirement | Why | Check id | Who sets it up |
|---|---|---|---|---|
| 1 | Windows 10/11 and Windows PowerShell 5.1 | The bridge uses the Microsoft Store app package (`Get-AppxPackage`) and PowerShell | `os` | — |
| 2 | Claude Code with plugin support and Git | Runs the plugin and adds the marketplace from GitHub | — | User |
| 3 | Codex desktop app, package `OpenAI.Codex` (Microsoft Store, publisher id `2p2nqsd0c76g0`) | Ships the official `codex.exe` and Windows sandbox helpers; no npm copy is used | `app`, `cli`, `helpers` | **User** (see below) |
| 4 | Isolated home `%USERPROFILE%\.codex-claude\config.toml` (or `%CODEX_DELEGATE_HOME%\config.toml`), matching `templates\config.toml` | No plugins, MCP servers, hooks, sub-agents, browser, computer use, image generation, or web search; read-only; never prompts. Codex's bundled system skills still load; user skills are not installed there | `config`, `env` | Setup, from the template, after confirmation |
| 5 | Plugin bridge files and bundled subagents (`SKILL.md`, `REQUIREMENTS.md`, `templates\config.toml`, scripts, `agents\gpt-sol.md`, `agents\gpt-astra.md`) | The call path, sign-in helper, quota reader, smoke test, and background wrapper subagents | `bridge`, `agents` | Part of this plugin |
| 6 | No third-party ChatGPT-token router running | OpenAI terms: no proxies, no token reuse, no account pools | `router` | **User approves** disabling it (see below) |
| 7 | ChatGPT sign-in under the isolated home with the user's **own** ChatGPT account (plan with Codex access) | `codex exec` uses it; usage counts against that account's plan quota | `signin` | **User only** |
| 8 | Network access to OpenAI | Every task calls OpenAI | `doctor:network.provider_reachability` | — |
| 9 | Restart Claude Code after installing the plugin | Loads bundled subagents (`gpt-sol`, `gpt-astra`) and the `SessionStart` hook | — | User |

## Install the desktop app (user, official source only)

- The required Microsoft Store package identity is `OpenAI.Codex` with publisher id
  `2p2nqsd0c76g0` and signature kind `Store`. `codex-prereqs.ps1` fails on any other
  publisher or signature.
- Install OpenAI's Codex app from the Microsoft Store. Never use a third-party mirror,
  repackaged installer, or npm package for this bridge.
- The bridge requires `OpenAI.Codex`; whether a separate ChatGPT desktop app ships
  `codex.exe` is not verified.
- The Microsoft Store app updates automatically. After an update, run
  `/codex-delegate:codex-check` with `-Isolation` to verify that CLI flags and sandbox
  guard rails still work as expected.

## Isolated Codex home (`CODEX_DELEGATE_HOME`)

By default, all bridge scripts store config, credentials, sessions, lock files, and call
logs in `%USERPROFILE%\.codex-claude`, completely separate from the desktop app's own
`%USERPROFILE%\.codex`. To use a different directory, set the `CODEX_DELEGATE_HOME`
environment variable to the desired folder path before running setup, sign-in, and Claude Code.

## Sign-in (the user does this, never the agent)

In a terminal (replace `<plugin-root>` with the installed plugin directory, typically
`%USERPROFILE%\.claude\plugins\cache\codex-delegate\codex-delegate\<version>`):

PowerShell:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<plugin-root>\scripts\codex-claude.ps1" login
```

A browser opens at `auth.openai.com`; sign in with your own ChatGPT account. An agent
never types, asks for, reads, or stores passwords, tokens, or API keys, and never opens
`auth.json`. `login status` must say `Logged in using ChatGPT`. Signing in with an API
key would bill per token instead of using the ChatGPT plan quota; this bridge is set up
for the ChatGPT sign-in.

## Third-party router (if `router` is `FAIL`)

A third-party "Codex Router" (scheduled tasks or processes listening on local ports
4200-4212 that read ChatGPT tokens and forward requests) breaks OpenAI's rules. With the
user's approval: export the scheduled tasks' XML to an archive folder, run
`Disable-ScheduledTask` on them, stop processes whose command line matches `codex-router`,
move any router agents or skills out of `%USERPROFILE%\.codex` into the archive folder
(without deleting files), and confirm the local ports are closed.

## Rules that setup never breaks

- Official bundled `codex.exe` only; no proxy, no `base_url`, no `model_provider` override.
- One ChatGPT account for this bridge; never switch, rotate, or pool accounts to get past
  a usage limit.
- The desktop app's own `%USERPROFILE%\.codex` is not modified, except the router cleanup the user approves.
