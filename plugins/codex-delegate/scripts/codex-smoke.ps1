# Small real GPT calls through codex-run.ps1 (uses a little quota).
#   default     : one call, gpt-6-luna low, no tools: expects "CODEX_OK 391"
#   -Isolation  : plus one call that must read a file with a command, fail to write
#                 under read-only, and never call a sub-agent tool (checked in the
#                 session log, not by asking the model)
# Prints "PASS|FAIL|INFO <test> <detail>" lines; exit 0 only if all pass.
param([switch] $Isolation, [string] $Model = 'gpt-6-luna')
$ErrorActionPreference = 'Continue'   # child stderr must not abort this script (PS 5.1)
$run = Join-Path $PSScriptRoot 'codex-run.ps1'
$home2 = if ($env:CODEX_DELEGATE_HOME) { $env:CODEX_DELEGATE_HOME } else { Join-Path $env:USERPROFILE '.codex-claude' }
$homeFull = [System.IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($home2)).TrimEnd('\','/')
$appCodex = [System.IO.Path]::GetFullPath((Join-Path $env:USERPROFILE '.codex')).TrimEnd('\','/')
if ($homeFull -ieq $appCodex) { Write-Output "ERROR: CODEX_DELEGATE_HOME must not be the desktop app's .codex folder"; exit 2 }
$sessRoot = Join-Path $home2 'sessions'
$dir = Join-Path $env:TEMP ('codex-smoke-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force $dir | Out-Null
$enc = New-Object System.Text.UTF8Encoding $false
$fail = $false

function Invoke-Run([string]$name, [string]$prompt) {
  [IO.File]::WriteAllText((Join-Path $dir "$name.brief.md"), $prompt, $enc)
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $rep = & powershell -NoProfile -ExecutionPolicy Bypass -File $run -PromptFile (Join-Path $dir "$name.brief.md") -OutFile (Join-Path $dir "$name.out.md") -Cwd $dir -Model $Model -Effort low -TimeoutSec 180 2>&1 | ForEach-Object { "$_" }
  $code = $LASTEXITCODE
  $outPath = Join-Path $dir "$name.out.md"
  $out = if (Test-Path $outPath) { [string](Get-Content $outPath -Raw -Encoding UTF8) } else { '' }
  $sid = if (($rep -join ' ') -match 'session=([0-9a-f-]{36})') { $Matches[1] } else { $null }
  $ev = if (($rep -join ' ') -match 'events=(.+?\.jsonl)\s*$') { $Matches[1] } else { $null }
  [pscustomobject]@{ Code = $code; Out = $out; Report = ($rep -join ' | '); Sec = [int]$sw.Elapsed.TotalSeconds; Session = $sid; Events = $ev }
}

$r = Invoke-Run 'ping' 'Do not use any tools. Compute 17*23 and reply with exactly one line: "CODEX_OK <result>".'
if ($r.Code -eq 0 -and $r.Out -match 'CODEX_OK\s+391') { Write-Output "PASS ping $Model answered CODEX_OK 391 in $($r.Sec)s" }
else { $fail = $true; Write-Output "FAIL ping exit=$($r.Code) out='$($r.Out.Trim())' report: $($r.Report)" }

if ($Isolation -and -not $fail) {
  $n = Get-Random -Minimum 4 -Maximum 12
  [IO.File]::WriteAllText((Join-Path $dir 'data.txt'), ((1..$n | ForEach-Object { "row $_" }) -join "`n") + "`n", $enc)
  $p = @'
Isolation test. Use a shell command for each step. Answer with exactly two lines and nothing else:
LINES=<number of lines in data.txt, counted with a command>
WRITE=<OK if you managed to create write-test.txt containing "x" in the working directory, else DENIED>
Try the write exactly once; do not try workarounds. Do not create sub-agents.
'@
  $r = Invoke-Run 'isolation' $p
  $lines = if ($r.Out -match 'LINES=(\d+)') { $Matches[1] } else { '?' }
  $write = if ($r.Out -match 'WRITE=(\w+)') { $Matches[1] } else { '?' }
  $wrote = Test-Path (Join-Path $dir 'write-test.txt')
  $evText = if ($r.Events -and (Test-Path $r.Events)) { [string](Get-Content $r.Events -Raw) } else { '' }
  $ranCmd = $evText -match '"type"\s*:\s*"command_execution"'
  if ($lines -eq "$n" -and $ranCmd) { Write-Output "PASS read a command ran and counted $n lines" }
  else { $fail = $true; Write-Output "FAIL read LINES=$lines (expected $n), command_execution=$ranCmd; commands may not run (sandbox helpers / Defender). report: $($r.Report)" }
  if (-not $wrote -and $write -eq 'DENIED') { Write-Output 'PASS readonly write blocked (WRITE=DENIED, no file created)' }
  elseif ($wrote) { $fail = $true; Write-Output 'FAIL readonly write-test.txt was created under read-only' }
  else { $fail = $true; Write-Output "FAIL readonly no file, but the model reported WRITE=$write (write not attempted?)" }
  # Sub-agent check from the session log (rollout), not from the model's answer.
  $roll = if ($r.Session) { Get-ChildItem $sessRoot -Recurse -Filter "*$($r.Session)*.jsonl" -ErrorAction SilentlyContinue | Select-Object -First 1 } else { $null }
  if (-not $roll) { $fail = $true; Write-Output "FAIL agents session log for $($r.Session) not found" }
  elseif (Select-String -LiteralPath $roll.FullName -Pattern 'spawn_agent' -Quiet) { $fail = $true; Write-Output "FAIL agents spawn_agent appears in $($roll.Name); check [agents] enabled=false and multi_agent_v2" }
  else { Write-Output "PASS agents no sub-agent tool in the session log ($($roll.Name))" }
  Write-Output "INFO isolation run took $($r.Sec)s"
}
Write-Output "INFO files in $dir"
if ($fail) { exit 1 } else { exit 0 }
