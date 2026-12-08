# Changelog

All notable changes to the codex-delegate plugin. Versions follow `plugins/codex-delegate/.claude-plugin/plugin.json`.

## 0.1.0 — 2026-12-08

First public release as a Claude Code plugin and single-plugin marketplace.

### Added
- PowerShell 5.1 delegation bridge under `plugins/codex-delegate/scripts/`:
  - `codex-run.ps1`: single-run locked runner using the official bundled `codex.exe` from the Microsoft Store `OpenAI.Codex` desktop app, with an isolated `CODEX_HOME` (`%USERPROFILE%\.codex-claude`, overridable via `CODEX_DELEGATE_HOME`), read-only default sandbox, optional `-Write` (uses Codex's `workspace-write` sandbox rooted at `-Cwd`; Codex may also allow its own temp folders), opt-in `-WebSearch`, `-Resume`, and `-TimeoutSec` (30–1800 s, default 540 s).
  - `codex-claude.ps1`: restricted sign-in helper (`login`, `login status`, `logout`) for the isolated Codex home.
  - `codex-prereqs.ps1`: prerequisite and safety checker (full mode and `-Quick` mode for the `SessionStart` hook).
  - `codex-smoke.ps1`: end-to-end smoke test (`CODEX_OK 391`) with optional `-Isolation` verification (read command, read-only write block, no sub-agent tool in session log).
  - `gpt-quota.ps1`: zero-call reader of the last known 5-hour and weekly usage from the newest session log.
- Isolated configuration template (`templates/config.toml`) disabling plugins, MCP servers, hooks, sub-agents, browser/computer use, image generation, and web search by default.
- `codex-delegate` skill and Artificial Analysis v5.0.2 (2026-12-03) model benchmark reference (`skills/codex-delegate/references/benchmarks-2026-12-03.md`).
- Bundled subagents `gpt-sol` (default everyday route) and `gpt-astra` (expensive, explicit user request only).
- Slash commands `/codex-delegate:codex-setup` and `/codex-delegate:codex-check`.
- `SessionStart` (`startup`) hook running `codex-prereqs.ps1 -Quick` (silent when ready, always exits 0).
- Documentation: `README.md`, `INSTALL-PROMPT.md`, `REQUIREMENTS.md`, and `LICENSE`.
