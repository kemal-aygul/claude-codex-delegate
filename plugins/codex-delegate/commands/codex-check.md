---
description: Check that the Codex desktop app, isolated config, sign-in, and GPT bridge work end to end
allowed-tools: PowerShell, Bash, Read
---

Check the `codex-delegate` bridge step by step and stop at the first `FAIL` or `MISSING`. Run all scripts with:
`powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/<script>.ps1" <args>`

1. **Prerequisites (no model call, no quota):** run `${CLAUDE_PLUGIN_ROOT}/scripts/codex-prereqs.ps1`.
   Each line is `<STATUS> <id> <detail>`. Report the desktop app version, CLI version and path,
   sign-in status, the `models` line (allowed models still offered, any newly offered GPT models),
   and the `quota` line.
   - Any `FAIL` or `MISSING`: stop and offer `/codex-delegate:codex-setup`.
   - `WARN lock` with an active run: wait; do not start another call.
2. **Real call (uses a little GPT quota):** before running it, tell the user in one line
   ("GPT-6 Luna low, 1-2 small calls, ~10-30 s"). Run `${CLAUDE_PLUGIN_ROOT}/scripts/codex-smoke.ps1`;
   add `-Isolation` when the user asked for a full check, after a Codex desktop app update,
   or when step 1 showed a new CLI version. Pass only if every line is `PASS`.
   - `FAIL ping` with a usage-limit error: report the reset time if shown, and do not retry.
   - `FAIL read`: the sandbox helpers are not found on `PATH` or Microsoft Defender blocks them;
     check `doctor:sandbox.helpers` and the Defender note from `codex doctor`.
   - `FAIL readonly` or `FAIL agents`: stop using the bridge and tell the user; the isolation
     guard rails are broken (`agents` is checked in the session log, not from the model's answer).
3. **Quota after the call:** run `${CLAUDE_PLUGIN_ROOT}/scripts/gpt-quota.ps1` and report the
   last known 5-hour and weekly usage.

Never run `${CLAUDE_PLUGIN_ROOT}/scripts/codex-claude.ps1 login` or `logout` yourself, never
open or print `auth.json`, and never retry a failed call in a loop.

Finish with a short table: step, result (pass/fail), and detail (app/CLI version, sign-in,
model used, duration, 5-hour and weekly usage). On any failure, offer `/codex-delegate:codex-setup`.
