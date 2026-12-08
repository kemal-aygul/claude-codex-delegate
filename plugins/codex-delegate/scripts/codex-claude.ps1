# Sign-in helper for the isolated delegation home (%USERPROFILE%\.codex-claude,
# or $env:CODEX_DELEGATE_HOME). Only login commands are allowed; delegated runs
# go through codex-run.ps1 (lock + log).
# Usage: codex-claude.ps1 login | codex-claude.ps1 login status | codex-claude.ps1 logout
$ErrorActionPreference = 'Stop'
$ok = ($args.Count -eq 1 -and $args[0] -in 'login','logout') -or
      ($args.Count -eq 2 -and $args[0] -eq 'login' -and $args[1] -eq 'status')
if (-not $ok) { Write-Output 'Only "login", "login status" or "logout" are allowed here. Use codex-run.ps1 for tasks.'; exit 2 }
$pkg = Get-AppxPackage -Name OpenAI.Codex
if (-not $pkg) { Write-Output 'ERROR: OpenAI.Codex desktop app is not installed.'; exit 2 }
$exe = Join-Path $pkg.InstallLocation 'app\resources\codex.exe'
if (-not (Test-Path -LiteralPath $exe)) { Write-Output "ERROR: codex.exe not found at $exe"; exit 2 }
$home2 = if ($env:CODEX_DELEGATE_HOME) { $env:CODEX_DELEGATE_HOME } else { Join-Path $env:USERPROFILE '.codex-claude' }
$homeFull = [System.IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($home2)).TrimEnd('\','/')
$appCodex = [System.IO.Path]::GetFullPath((Join-Path $env:USERPROFILE '.codex')).TrimEnd('\','/')
if ($homeFull -ieq $appCodex) { Write-Output "ERROR: CODEX_DELEGATE_HOME must not be the desktop app's .codex folder"; exit 2 }
$env:CODEX_HOME = $home2
$env:PATH = (Split-Path $exe) + ';' + $env:PATH
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
& $exe @args
exit $LASTEXITCODE
