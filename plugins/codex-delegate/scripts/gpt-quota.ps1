# Last known Codex (GPT) usage for the delegation account, read from the newest
# session log in %USERPROFILE%\.codex-claude (or $env:CODEX_DELEGATE_HOME).
# Makes no model call and uses no quota.
# The figures are as of the last GPT run; a window whose reset time has passed is
# reported as 0 % used.
$ErrorActionPreference = 'Stop'
$home2 = if ($env:CODEX_DELEGATE_HOME) { $env:CODEX_DELEGATE_HOME } else { Join-Path $env:USERPROFILE '.codex-claude' }
$homeFull = [System.IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($home2)).TrimEnd('\','/')
$appCodex = [System.IO.Path]::GetFullPath((Join-Path $env:USERPROFILE '.codex')).TrimEnd('\','/')
if ($homeFull -ieq $appCodex) { Write-Output "ERROR: CODEX_DELEGATE_HOME must not be the desktop app's .codex folder"; exit 2 }
$sessions = Join-Path $home2 'sessions'
$files = Get-ChildItem $sessions -Recurse -Filter *.jsonl -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
$rl = $null; $asOf = $null
foreach ($f in $files | Select-Object -First 20) {
  $hit = Select-String -LiteralPath $f.FullName -Pattern '"rate_limits"' | Select-Object -Last 1
  if ($hit) {
    try {
      $obj = $hit.Line | ConvertFrom-Json
      $stack = @($obj); while ($stack.Count -and -not $rl) {
        $cur = $stack[0]; $stack = @($stack | Select-Object -Skip 1)
        if ($cur -is [psobject]) { foreach ($p in $cur.PSObject.Properties) { if ($p.Name -eq 'rate_limits' -and $p.Value) { $rl = $p.Value; break } elseif ($p.Value -is [psobject] -or $p.Value -is [array]) { $stack += $p.Value } } }
      }
    } catch {}
    if ($rl) { $asOf = $f.LastWriteTime; break }
  }
}
if (-not $rl) { Write-Output 'gpt: no usage data yet (no GPT run logged). Treat as unknown.'; exit 0 }
$now = [DateTimeOffset]::UtcNow
function Show-Window($name, $w) {
  if (-not $w) { return "${name}: n/a" }
  $reset = [DateTimeOffset]::FromUnixTimeSeconds([int64]$w.resets_at)
  $used = if ($reset -le $now) { 0 } else { [double]$w.used_percent }
  $left = $reset - $now; $in = if ($left.TotalSeconds -le 0) { 'passed' } elseif ($left.TotalDays -ge 1) { '{0}d {1}h' -f [int][Math]::Floor($left.TotalDays), $left.Hours } else { '{0}h {1}m' -f [int][Math]::Floor($left.TotalHours), $left.Minutes }
  return ('{0}: {1}% used, resets {2:yyyy-MM-dd HH:mm} UTC (in {3})' -f $name, $used, $reset.UtcDateTime, $in)
}
Write-Output ('gpt plan={0} as_of={1:yyyy-MM-dd HH:mm} UTC (last run)' -f $rl.plan_type, $asOf.ToUniversalTime())
# Label windows by their length, not by primary/secondary position.
$wins = @($rl.primary, $rl.secondary) | Where-Object { $_ }
$short = $wins | Where-Object { [int]$_.window_minutes -le 360 } | Select-Object -First 1
$long = $wins | Where-Object { [int]$_.window_minutes -ge 1440 } | Select-Object -First 1
Write-Output ('  ' + (Show-Window '5-hour' $short))
Write-Output ('  ' + (Show-Window 'weekly' $long))
if ($rl.rate_limit_reached_type) {
  $active = $wins | Where-Object { [DateTimeOffset]::FromUnixTimeSeconds([int64]$_.resets_at) -gt $now -and [double]$_.used_percent -ge 98 }
  if ($active) { Write-Output "  LIMIT REACHED: $($rl.rate_limit_reached_type)" }
}
