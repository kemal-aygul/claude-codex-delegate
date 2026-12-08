# Checks everything the codex-delegate plugin needs. Makes no model call and uses
# no quota. One line per item: "<OK|MISSING|WARN|FAIL> <id> <detail>".
#   (full)  all checks, including sign-in, `codex doctor`, models and quota (~5 s).
#           Exit 1 if anything is MISSING or FAIL, else 0.
#   -Quick  file and process checks only (~3 s), for a SessionStart hook: prints
#           nothing when all is well; otherwise a header, the problem lines and a
#           hint. Always exits 0 (Claude Code drops hook output on non-zero exit).
param([switch] $Quick)
$ErrorActionPreference = 'Continue'
$bad = $false
$lines = New-Object System.Collections.Generic.List[string]
function Out-Item([string]$status, [string]$id, [string]$detail) {
  if ($status -in 'MISSING','FAIL') { $script:bad = $true }
  $script:lines.Add(('{0} {1} {2}' -f $status, $id, $detail))
}
$pluginRoot = Split-Path -Parent $PSScriptRoot
$home2 = if ($env:CODEX_DELEGATE_HOME) { $env:CODEX_DELEGATE_HOME } else { Join-Path $env:USERPROFILE '.codex-claude' }
$publisher = '2p2nqsd0c76g0'   # OpenAI.Codex Microsoft Store package

Out-Item 'OK' 'os' ("Windows " + [Environment]::OSVersion.Version)

# 1. Desktop app (official source of codex.exe): OpenAI.Codex from the Microsoft Store
$pkg = Get-AppxPackage -Name OpenAI.Codex -ErrorAction SilentlyContinue | Sort-Object { [version]$_.Version } -Descending | Select-Object -First 1
$exe = $null
if ($pkg) {
  if ($pkg.PublisherId -ne $publisher -or "$($pkg.SignatureKind)" -ne 'Store') {
    Out-Item 'FAIL' 'app' "OpenAI.Codex $($pkg.Version) has publisher $($pkg.PublisherId), signature $($pkg.SignatureKind); expected $publisher, Store"
  } else { Out-Item 'OK' 'app' "OpenAI.Codex $($pkg.Version) (Store, publisher $publisher)" }
  $exe = Join-Path $pkg.InstallLocation 'app\resources\codex.exe'
  if (Test-Path -LiteralPath $exe) { Out-Item 'OK' 'cli' $exe } else { Out-Item 'FAIL' 'cli' "codex.exe not in the app package ($exe)"; $exe = $null }
  $res = Join-Path $pkg.InstallLocation 'app\resources'
  $miss = 'codex-windows-sandbox-setup.exe','codex-command-runner.exe' | Where-Object { -not (Test-Path (Join-Path $res $_)) }
  if ($miss) { Out-Item 'FAIL' 'helpers' ("missing: " + ($miss -join ', ')) } else { Out-Item 'OK' 'helpers' 'sandbox helpers present' }
} else { Out-Item 'MISSING' 'app' 'OpenAI.Codex desktop app (Microsoft Store) not installed' }

# 2. Isolated home and its config: every setting of the template must be present
$homeFull = [System.IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($home2)).TrimEnd('\','/')
$appCodex = [System.IO.Path]::GetFullPath((Join-Path $env:USERPROFILE '.codex')).TrimEnd('\','/')
$homeBad = ($homeFull -ieq $appCodex)
if ($homeBad) {
  Out-Item 'FAIL' 'home' "CODEX_DELEGATE_HOME must not be the desktop app's .codex folder ($homeFull)"
} else {
  $cfg = Join-Path $home2 'config.toml'
  $tpl = Join-Path $pluginRoot 'templates\config.toml'
  if (Test-Path -LiteralPath $cfg) {
    $live = Get-Content -LiteralPath $cfg | ForEach-Object { ($_ -replace '#.*$','').Trim() } | Where-Object { $_ }
    $want = if (Test-Path $tpl) { Get-Content -LiteralPath $tpl | ForEach-Object { ($_ -replace '#.*$','').Trim() } | Where-Object { $_ } } else { @() }
    $problems = @()
    if (-not $want) { $problems += "template missing ($tpl)" }
    # Compare "section + line" so the same key in another table does not count.
    function Get-Keyed($rows) { $sec = ''; foreach ($r in $rows) { if ($r -match '^\[.*\]$') { $sec = $r } else { "$sec $($r -replace '\s+',' ')" } } }
    $liveK = @(Get-Keyed $live); $wantK = @(Get-Keyed $want)
    $lack = $wantK | Where-Object { $liveK -notcontains $_ }
    if ($lack) { $problems += ('differs from template: ' + (($lack | Select-Object -First 5) -join '; ')) }
    $txt = $live -join "`n"
    if ($txt -match '(?m)^\[mcp_servers') { $problems += 'mcp_servers present' }
    if ($txt -match '(?m)^\[model_providers' -or $txt -match '(?m)^(model_provider|base_url|openai_base_url|chatgpt_base_url)\s*=') { $problems += 'custom provider/base_url (proxy risk)' }
    if ($problems) { Out-Item 'FAIL' 'config' ($problems -join ' | ') } else { Out-Item 'OK' 'config' "$cfg matches template" }
  } else { Out-Item 'MISSING' 'config' "$cfg (template: $tpl)" }
}
$envBad = 'OPENAI_BASE_URL','OPENAI_API_BASE','CODEX_API_KEY','OPENAI_API_KEY' | Where-Object { [Environment]::GetEnvironmentVariable($_) }
if ($envBad) { Out-Item 'FAIL' 'env' ("set: " + ($envBad -join ', ') + " (would bypass the ChatGPT sign-in or redirect traffic)") }
$proxy = 'HTTPS_PROXY','HTTP_PROXY','ALL_PROXY' | Where-Object { [Environment]::GetEnvironmentVariable($_) }
if ($proxy) { Out-Item 'WARN' 'env' ("proxy variables set: " + ($proxy -join ', ') + "; make sure it is not a token-forwarding router") }
if (-not $envBad -and -not $proxy) { Out-Item 'OK' 'env' 'no base-URL, API-key or proxy variables' }

# 3. Plugin bridge files and bundled agents
$files = 'skills\codex-delegate\SKILL.md','REQUIREMENTS.md','templates\config.toml','scripts\codex-run.ps1','scripts\codex-claude.ps1','scripts\gpt-quota.ps1','scripts\codex-smoke.ps1'
$mf = $files | Where-Object { -not (Test-Path (Join-Path $pluginRoot $_)) }
if ($mf) { Out-Item 'FAIL' 'bridge' ("missing: " + ($mf -join ', ')) } else { Out-Item 'OK' 'bridge' $pluginRoot }
$ag = 'gpt-sol.md','gpt-astra.md' | Where-Object { -not (Test-Path (Join-Path $pluginRoot "agents\$_")) }
if ($ag) { Out-Item 'FAIL' 'agents' ("missing in plugin: " + ($ag -join ', ')) } else { Out-Item 'OK' 'agents' 'gpt-sol, gpt-astra' }

# 4. No third-party ChatGPT-token router (OpenAI rules). Ports count only when the
#    owning process is a router process, so other dev servers on 4200 do not trip it.
$tasks = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -match 'Codex Router' -and $_.State -ne 'Disabled' }
$routerProcs = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
  $_.ProcessId -ne $PID -and $_.CommandLine -match 'codex-router[\\/](src|work)|start-codex-router|litellm.*codex-router' }
$routerPids = @($routerProcs | ForEach-Object ProcessId)
$ports = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -ge 4200 -and $_.LocalPort -le 4212 -and $routerPids -contains $_.OwningProcess }
if ($tasks -or $routerProcs) {
  Out-Item 'FAIL' 'router' ("third-party router active: tasks={0} processes={1} ports={2}" -f @($tasks).Count, $routerPids.Count, (@($ports | ForEach-Object LocalPort) -join ','))
} else { Out-Item 'OK' 'router' 'no Codex Router task or process' }

# 5. Run lock (WARN only; ignored by the quick hook)
if (-not $homeBad) {
  $lock = Join-Path $home2 'claude-run.lock'
  if (Test-Path -LiteralPath $lock) {
    $ids = (Get-Content -LiteralPath $lock) -split '\s+' | Where-Object { $_ -match '^\d+$' }
    $live2 = $ids | Where-Object { $pr = Get-Process -Id ([int]$_) -ErrorAction SilentlyContinue; $pr -and $pr.ProcessName -match '^(codex|powershell|pwsh)$' }
    if ($live2) { Out-Item 'WARN' 'lock' "a GPT run is active (pid $($live2 -join ','))" } else { Out-Item 'WARN' 'lock' 'stale lock (the next run clears it)' }
  } else { Out-Item 'OK' 'lock' 'no active GPT run' }
}

if ($Quick) {
  $issues = $lines | Where-Object { $_ -match '^(MISSING|FAIL|WARN) ' -and $_ -notmatch '^WARN lock ' }
  if ($issues) {
    Write-Output 'codex-delegate (GPT bridge) prerequisites need attention:'
    $issues | ForEach-Object { Write-Output "  $_" }
    Write-Output 'Offer /codex-delegate:codex-setup to the user before using GPT routes.'
  }
  exit 0
}

if ($exe -and -not $homeBad) {
  $env:CODEX_HOME = $home2
  $env:PATH = (Split-Path $exe) + ';' + $env:PATH
  # 6. Sign-in (the user signs in; this only reads the status)
  $ls = ((& $exe login status 2>&1 | ForEach-Object { "$_" }) -join ' ').Trim()
  if ($LASTEXITCODE -eq 0 -and $ls -match 'ChatGPT') { Out-Item 'OK' 'signin' $ls }
  elseif ($LASTEXITCODE -eq 0) { Out-Item 'FAIL' 'signin' "$ls (expected a ChatGPT sign-in, not an API key)" }
  else { Out-Item 'MISSING' 'signin' "not signed in under $home2" }
  # 7. Official codex doctor (no model call)
  try {
    $d = (& $exe doctor --json 2>$null | Out-String) | ConvertFrom-Json
    Out-Item 'OK' 'version' $d.codexVersion
    foreach ($id in 'config.load','auth.credentials','mcp.config','sandbox.helpers','installation','network.provider_reachability','state.paths') {
      $c = $d.checks.$id
      if (-not $c) { Out-Item 'WARN' "doctor:$id" 'not reported by this version'; continue }
      $st = switch ($c.status) { 'ok' { 'OK' } 'warning' { 'WARN' } default { 'FAIL' } }
      $extra = if ($id -eq 'config.load' -and $c.details.'startup warning') { ' - ' + $c.details.'startup warning' } else { '' }
      if ($id -eq 'config.load' -and $c.details.'model provider' -and $c.details.'model provider' -ne 'openai') { $st = 'FAIL'; $extra += " - provider is '$($c.details.'model provider')', expected openai" }
      Out-Item $st "doctor:$id" ($c.summary + $extra)
    }
  } catch { Out-Item 'WARN' 'doctor' "codex doctor failed: $($_.Exception.Message)" }
}
if (-not $homeBad) {
  # 8. Models offered to this account (cache of the isolated home, not the desktop app's)
  $mc = Join-Path $home2 'models_cache.json'
  $allowed = 'gpt-6.2-astra','gpt-6.2-sol','gpt-6.1-terra','gpt-6-luna'
  if (Test-Path -LiteralPath $mc) {
    $slugs = (Select-String -LiteralPath $mc -Pattern '"slug"\s*:\s*"([^"]+)"' -AllMatches).Matches | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
    $gone = $allowed | Where-Object { $slugs -notcontains $_ }
    $new = $slugs | Where-Object { $_ -match '^gpt-' -and $allowed -notcontains $_ -and $_ -notmatch '^gpt-(5\.|6-|6\.1-sol|reserve)' }
    if ($gone) { Out-Item 'WARN' 'models' ("allowed but not offered: " + ($gone -join ', ') + "; update `$allowed in codex-run.ps1") }
    else { Out-Item 'OK' 'models' ("allowed: " + ($allowed -join ', ') + "; offered: " + @($slugs).Count) }
    if ($new) { Out-Item 'WARN' 'models' ("new GPT models offered: " + ($new -join ', ') + "; tell the user so the tables can be updated") }
  } else { Out-Item 'WARN' 'models' 'no models_cache.json yet (created by the first run)' }
  # 9. Quota (last known, from logs)
  $q = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'gpt-quota.ps1') 2>&1 | ForEach-Object { "$_".Trim() }) -join ' | '
  if ($q -match 'LIMIT REACHED') { Out-Item 'WARN' 'quota' $q } else { Out-Item 'OK' 'quota' $q }
}

$lines | ForEach-Object { Write-Output $_ }
if ($bad) { exit 1 } else { exit 0 }
