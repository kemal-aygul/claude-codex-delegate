---
description: Check and configure everything the codex-delegate plugin needs (Codex desktop app, isolated config, sign-in), then verify with codex-check
allowed-tools: PowerShell, Bash, Read, Write
---

Set up this machine for the `codex-delegate` plugin. Run all scripts with:
`powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/<script>.ps1" <args>`

1. Read `${CLAUDE_PLUGIN_ROOT}/REQUIREMENTS.md`. It lists every requirement, who sets it up,
   and the only sources and actions allowed.
2. Run `${CLAUDE_PLUGIN_ROOT}/scripts/codex-prereqs.ps1` (full mode). Each line is
   `<STATUS> <id> <detail>`.
3. Show the user a short table: requirement, status, detail. If nothing is `MISSING`, `FAIL`,
   or `WARN` (other than `lock`), skip to step 6.
4. Fix items in this order, asking the user to confirm before each change (one confirmation
   may cover several items if the user says so):
   - `app` `MISSING` or `FAIL`: the user installs the official Codex desktop app (`OpenAI.Codex`)
     from the Microsoft Store as `REQUIREMENTS.md` describes. Do not install it from any other
     source and do not use npm for this bridge.
   - `router` `FAIL`: explain that a third-party ChatGPT-token router violates OpenAI's terms,
     then follow `REQUIREMENTS.md` ("Third-party router": archive, disable, stop; no deletion)
     only after the user approves.
   - `config` `MISSING`: create the isolated home directory (`%USERPROFILE%\.codex-claude`, or
     `$env:CODEX_DELEGATE_HOME` if set) and copy `${CLAUDE_PLUGIN_ROOT}/templates/config.toml`
     to `config.toml` inside it.
     `config` `FAIL`: show the missing or disallowed settings and the template's lines, and fix
     them after approval (back up the existing file first). Never add `model_provider`,
     `base_url`, MCP servers, or plugins.
   - `env` `FAIL`: explain which environment variables (`OPENAI_BASE_URL`, `OPENAI_API_BASE`,
     `CODEX_API_KEY`, `OPENAI_API_KEY`) would bypass the ChatGPT sign-in or redirect traffic,
     and ask the user to unset them.
   - `bridge`, `agents`, `cli`, or `helpers` `FAIL`: report it; these ship with the plugin or
     the desktop app and are not rebuilt here (reinstall the plugin or repair the app).
   If any action fails, show the error and stop; do not try alternatives the user did not approve.
5. `signin` `MISSING`: do not sign in for the user, do not run the login command yourself,
   and never type, ask for, read, or store passwords, tokens, or API keys. Ask the user to run
   this command in their own PowerShell terminal (replace `<plugin-root>` with the actual
   resolved path of `${CLAUDE_PLUGIN_ROOT}` so they can copy-paste it directly):
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "<plugin-root>\scripts\codex-claude.ps1" login
   ```
   Ask them to finish the browser sign-in with their **own** ChatGPT account and tell you when
   done. Remind them: use one account for this bridge and never switch accounts to get past limits.
6. Run `${CLAUDE_PLUGIN_ROOT}/scripts/codex-prereqs.ps1` again. Then read
   `${CLAUDE_PLUGIN_ROOT}/commands/codex-check.md` and follow its steps (it makes one or two
   small real GPT calls; tell the user first).
7. If the plugin was just installed in this session, tell the user to restart Claude Code so
   the bundled subagents (`gpt-sol`, `gpt-astra`) and the `SessionStart` hook load cleanly.

End with a table: what was already there, what was restored or changed, and what the user
still has to do.
