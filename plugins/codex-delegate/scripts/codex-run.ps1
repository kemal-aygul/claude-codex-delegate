# One delegated Codex task, called by Claude Code. Enforces the bridge's guard rails:
# official bundled CLI only, isolated CODEX_HOME (%USERPROFILE%\.codex-claude or
# $env:CODEX_DELEGATE_HOME), one run at a time, no automatic retries, every call logged.
# Prompt is read from a UTF-8 file.
#
# Usage:
#   codex-run.ps1 -PromptFile <brief.md> -OutFile <result.md> -Cwd <project>
#                 [-Model gpt-6.2-sol] [-Effort medium] [-Write] [-WebSearch] [-Resume <session-id>]
#                 [-TimeoutSec 540]
# Exit codes: 0 ok, 1 = PowerShell parameter error (invalid/missing parameter) or codex.exe exit code 1, 2 = script validation error / codex.exe not found, 3 = another run active, 4 = timeout, other = codex exit code.
param(
  [Parameter(Mandatory)] [string] $PromptFile,
  [Parameter(Mandatory)] [string] $OutFile,
  [Parameter(Mandatory)] [string] $Cwd,
  [string] $Model = 'gpt-6.2-sol',
  [ValidateSet('low','medium','high','xhigh','max')] [string] $Effort = 'medium',
  [switch] $Write,
  # Opt-in OpenAI-hosted web search for this one call (config default: disabled).
  # Shell commands keep no network either way. Never for confidential content.
  [switch] $WebSearch,
  [string] $Resume,
  # Foreground tool calls end at 600 s: keep the default under that; up to 1800
  # only when the caller runs this script in the background.
  [ValidateRange(30, 1800)] [int] $TimeoutSec = 540
)
$ErrorActionPreference = 'Stop'
function Stop-Run([string] $msg) { Write-Output "ERROR: $msg"; exit 2 }
$allowed = 'gpt-6.2-astra','gpt-6.2-sol','gpt-6.1-terra','gpt-6-luna'
if ($allowed -notcontains $Model) { Stop-Run "Model '$Model' not in allowed list: $($allowed -join ', ')" }
if (-not (Test-Path -LiteralPath $PromptFile -PathType Leaf)) { Stop-Run "Prompt file not found: $PromptFile" }
if (-not (Test-Path -LiteralPath $Cwd -PathType Container)) { Stop-Run "Cwd not found: $Cwd" }
# Full paths without trailing backslashes (a trailing \ would escape the closing quote).
$PromptFile = (Resolve-Path -LiteralPath $PromptFile).Path
$Cwd = (Resolve-Path -LiteralPath $Cwd).Path.TrimEnd('\')
if ($Cwd -match '^[A-Za-z]:$') { $Cwd += '\.' }
$OutFile = [System.IO.Path]::GetFullPath($OutFile)
$pkg = Get-AppxPackage -Name OpenAI.Codex
if (-not $pkg) { Stop-Run 'OpenAI.Codex desktop app is not installed.' }
$exe = Join-Path $pkg.InstallLocation 'app\resources\codex.exe'
if (-not (Test-Path -LiteralPath $exe)) { Stop-Run "codex.exe not found at $exe" }

$home2 = if ($env:CODEX_DELEGATE_HOME) { $env:CODEX_DELEGATE_HOME } else { Join-Path $env:USERPROFILE '.codex-claude' }
$homeFull = [System.IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($home2)).TrimEnd('\','/')
$appCodex = [System.IO.Path]::GetFullPath((Join-Path $env:USERPROFILE '.codex')).TrimEnd('\','/')
if ($homeFull -ieq $appCodex) { Stop-Run "CODEX_DELEGATE_HOME must not be the desktop app's .codex folder" }
$logDir = Join-Path $home2 'claude-logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$lock = Join-Path $home2 'claude-run.lock'

# One run at a time. Atomic create. The lock holds "wrapperPID codexPID";
# it is live while either process still exists (also when this wrapper was killed
# by a tool timeout and codex.exe kept running), whatever its age.
function Test-LockLive {
  $ids = (Get-Content -LiteralPath $lock -ErrorAction SilentlyContinue) -split '\s+' | Where-Object { $_ -match '^\d+$' }
  foreach ($id in $ids) {
    $pr = Get-Process -Id ([int]$id) -ErrorAction SilentlyContinue
    if ($pr -and $pr.ProcessName -match '^(codex|powershell|pwsh)$') { return $true }
  }
  # Lock just created by another wrapper that has not written its PID yet.
  return ((Get-Date) - (Get-Item -LiteralPath $lock -ErrorAction SilentlyContinue).LastWriteTime).TotalSeconds -lt 10
}
$lockStream = $null
for ($i = 0; $i -lt 2 -and -not $lockStream; $i++) {
  try { $lockStream = [System.IO.File]::Open($lock, 'CreateNew', 'Write', 'None') }
  catch {
    if (Test-LockLive) {
      Add-Content -LiteralPath (Join-Path $logDir 'calls.log') -Encoding UTF8 -Value ('{0:o} busy-refused model={1} prompt={2}' -f (Get-Date), $Model, $PromptFile)
      Write-Output 'BUSY: another Codex run is active.'; exit 3
    }
    Remove-Item -LiteralPath $lock -Force -ErrorAction SilentlyContinue
  }
}
if (-not $lockStream) { Write-Output 'BUSY: could not take the run lock.'; exit 3 }
$pidBytes = [System.Text.Encoding]::ASCII.GetBytes("$PID")
$lockStream.Write($pidBytes, 0, $pidBytes.Length); $lockStream.Close()

try {
  $env:CODEX_HOME = $home2
  $sandbox = if ($Write) { 'workspace-write' } else { 'read-only' }
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $events = Join-Path $logDir "$stamp-events.jsonl"
  $errLog = Join-Path $logDir "$stamp-stderr.txt"

  $common = @('-m', $Model, '-c', "model_reasoning_effort=`"$Effort`"", '-s', $sandbox,
              '-C', $Cwd, '-o', $OutFile, '--json', '--skip-git-repo-check', '--ignore-rules', '--strict-config')
  if ($WebSearch) { $common += @('-c', 'web_search="live"') }
  $argList = if ($Resume) { @('exec') + $common + @('resume', $Resume, '-') } else { @('exec') + $common + @('-') }

  Add-Content -LiteralPath (Join-Path $logDir 'calls.log') -Encoding UTF8 -Value (
    '{0:o} start model={1} effort={2} sandbox={3} resume={4} cwd={5} prompt={6} out={7}' -f (Get-Date), $Model, $Effort, $sandbox, $Resume, $Cwd, $PromptFile, $OutFile)

  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $exe
  $psi.Arguments = ($argList | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"','\"') + '"' } else { $_ } }) -join ' '
  $psi.UseShellExecute = $false
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
  $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
  $psi.EnvironmentVariables['CODEX_HOME'] = $home2
  # Windows sandbox helpers (codex-windows-sandbox-setup.exe, codex-command-runner.exe)
  # live next to codex.exe in the app package; the desktop app puts them on PATH.
  $psi.EnvironmentVariables['PATH'] = (Split-Path $exe) + ';' + $env:PATH
  $p = [System.Diagnostics.Process]::Start($psi)
  Set-Content -LiteralPath $lock -Value "$PID $($p.Id)" -Encoding ASCII
  $outTask = $p.StandardOutput.ReadToEndAsync()
  $errTask = $p.StandardError.ReadToEndAsync()
  $bytes = [System.IO.File]::ReadAllBytes($PromptFile)
  $skip = if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { 3 } else { 0 }
  $timedOut = $false
  try {
    $p.StandardInput.BaseStream.Write($bytes, $skip, $bytes.Length - $skip)
    $p.StandardInput.Close()
  } catch { Write-Output "ERROR: could not send the prompt: $($_.Exception.Message)" }
  if (-not $p.WaitForExit($TimeoutSec * 1000)) {
    # Kill the whole tree so no child keeps running or holds the pipes open.
    & taskkill.exe /T /F /PID $p.Id | Out-Null
    $timedOut = $true
  }
  [void]$p.WaitForExit(15000)
  $code = if ($timedOut) { 4 } else { $p.ExitCode }
  $stdout = if ($outTask.Wait(15000)) { $outTask.Result } else { '' }
  $stderr = if ($errTask.Wait(15000)) { $errTask.Result } else { '' }
  $noBom = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText($events, $stdout, $noBom)
  [System.IO.File]::WriteAllText($errLog, $stderr, $noBom)

  # Short report: session id, token usage, errors. No retries on any failure.
  $sid = $null; $usage = $null; $errs = @()
  foreach ($line in ($stdout -split "`n")) {
    if (-not $line.Trim()) { continue }
    try { $ev = $line | ConvertFrom-Json } catch { continue }
    if ($ev.thread_id) { $sid = $ev.thread_id }
    if ($ev.type -eq 'turn.completed' -and $ev.usage) { $usage = $ev.usage }
    if ($ev.type -match 'error|failed') { $errs += ($line.Substring(0, [Math]::Min(300, $line.Length))) }
  }
  Add-Content -LiteralPath (Join-Path $logDir 'calls.log') -Encoding UTF8 -Value (
    '{0:o} end exit={1} session={2} usage={3}' -f (Get-Date), $code, $sid, ($usage | ConvertTo-Json -Compress))
  Write-Output "exit=$code session=$sid"
  if ($usage) { Write-Output ("usage=" + ($usage | ConvertTo-Json -Compress)) }
  if ($code -eq 4) { Write-Output "TIMEOUT after $TimeoutSec s; continue with -Resume $sid" }
  if ($errs) { Write-Output 'errors:'; $errs | Select-Object -First 3 | ForEach-Object { Write-Output "  $_" } }
  if ($code -ne 0 -and -not $errs) { Write-Output ('stderr tail: ' + (($stderr -split "`n" | Where-Object { $_.Trim() } | Select-Object -Last 3) -join ' | ')) }
  # Warn only on an actual sub-agent item, not on a printed tool list.
  if ($stdout -match '"type"\s*:\s*"collab[a-z_]*"' -and $stdout -notmatch 'thread limit reached') {
    Write-Output "WARNING: the run used spawn_agent; check the events log and $(Join-Path $home2 'config.toml') [features] multi_agent_v2 limit."
  }
  Write-Output "out=$OutFile events=$events"
  exit $code
} finally {
  Remove-Item -LiteralPath $lock -ErrorAction SilentlyContinue
}
