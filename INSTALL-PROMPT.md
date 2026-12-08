# Install prompt for Claude Code

Open a new Claude Code session on Windows, copy the entire text inside the **Prompt** box below, and send it as your first message. Claude installs the `codex-delegate` plugin, checks every prerequisite, configures the isolated Codex home after you confirm, and walks you through your own ChatGPT sign-in.

Requirements: Windows 10/11, PowerShell 5.1, Git, the official **Codex desktop app (`OpenAI.Codex`)** from the Microsoft Store, and a ChatGPT plan with Codex access.

Source: https://github.com/kemal-aygul/claude-codex-delegate

---

## Prompt

````text
Install and set up the Claude Code plugin "codex-delegate" on this Windows machine for me.
Source: https://github.com/kemal-aygul/claude-codex-delegate (public, unofficial). It lets
Claude Code delegate bounded tasks to OpenAI GPT models through the official Codex CLI
bundled with the Microsoft Store OpenAI.Codex desktop app.
Talk to me in the language I write in. Work step by step and tell me what each step did.

Rules
- Ask me before creating or modifying any files, disabling any tasks/processes, or changing
  any Claude Code settings.
- Use only the official Microsoft Store OpenAI.Codex desktop app for codex.exe. Never install
  an npm copy, mirror, repackaged installer, proxy, or token router.
- Never sign in for me, never run codex-claude.ps1 login/logout yourself, and never ask for,
  type, read, copy, or store passwords, tokens, auth.json, or API keys. The ChatGPT sign-in
  is mine to do in my own terminal.
- Run PowerShell scripts as:
  `powershell -NoProfile -ExecutionPolicy Bypass -File "<path>" <args>`
- If any step fails, show me the error and stop; do not try workarounds I have not approved.

Steps
1. Confirm this machine is Windows and find the Claude Code CLI (`claude` on PATH, or
   `~/.local/bin/claude.exe`). Print its version.
2. Install the marketplace and plugin with the CLI:
     claude plugin marketplace add kemal-aygul/claude-codex-delegate
     claude plugin install codex-delegate@codex-delegate --scope user
   If the CLI cannot be found or these fail, ask me to type these in Claude Code instead and
   wait for me:
     /plugin marketplace add kemal-aygul/claude-codex-delegate
     /plugin install codex-delegate@codex-delegate
3. Locate the installed plugin folder:
   `%USERPROFILE%\.claude\plugins\cache\codex-delegate\codex-delegate\<newest version>\`.
   Read its `REQUIREMENTS.md`.
4. Run the prerequisite check:
     powershell -NoProfile -ExecutionPolicy Bypass -File "<plugin-folder>\scripts\codex-prereqs.ps1"
   Each line reads `<STATUS> <id> <detail>`. Show me the result as a table.
5. Handle any MISSING or FAIL items in this order, asking for my confirmation before each change:
   - `app`: ask me to install OpenAI's official Codex desktop app (`OpenAI.Codex`) from the
     Microsoft Store, and wait until I confirm it is installed.
   - `router`: explain the OpenAI terms risk and follow `REQUIREMENTS.md` ("Third-party router")
     only after I approve.
   - `config`: create `%USERPROFILE%\.codex-claude` (or `$env:CODEX_DELEGATE_HOME` if set) and
     copy `<plugin-folder>\templates\config.toml` into it as `config.toml` (if an existing file
     differs, show the diff and back it up before updating).
   - `env`: list any disallowed base-URL or API-key variables so I can unset them.
6. If `signin` is MISSING: give me the exact PowerShell command using the resolved plugin path
   and ask me to run it in my own terminal and sign in with my own ChatGPT account:
     powershell -NoProfile -ExecutionPolicy Bypass -File "<plugin-folder>\scripts\codex-claude.ps1" login
   Wait for me to confirm sign-in is complete, then run `codex-prereqs.ps1` again.
7. Finish with a table: what was already there, what you configured, and what I still need to do.
   Then tell me to restart Claude Code completely and run `/codex-delegate:codex-check` in a
   new session (which makes one small real GPT call to confirm everything works and reports
   remaining quota).
````

Note: If you previously copied any of these skills or agents manually into your Claude folder, remove those copies to avoid duplicates.
