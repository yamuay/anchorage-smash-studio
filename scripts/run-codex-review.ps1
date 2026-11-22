<#
.SYNOPSIS
  Trusted launcher for one Codex review (OPS-002 /team-cycle). The only way Claude may start Codex
  (.claude/hooks/guard.py refuses direct `codex` launches).

.DESCRIPTION
  Pins: model gpt-6.2-sol, `-s read-only`, `--ephemeral`, project directory = this repository,
  prompt on stdin from a file OUTSIDE the repository, and a child environment without CODEX_HOME.
  Each FeatureId+Attempt can be reserved only once (exclusive reservation file); every run gets a
  fresh GUID directory outside the repository for result/stdout/stderr. User-level MCP servers in
  ~/.codex/config.toml are switched off for the run; an MCP definition the script cannot parse
  makes it stop (fail closed). Writes nothing inside the repository. Prints a JSON summary.
  This is a fence against mistakes, not a security boundary: anyone who can edit this file can
  change it, so changes to it must be reviewed.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts/run-codex-review.ps1 -FeatureId OPS-002 -Attempt 4 -PromptFile C:\Users\me\AppData\Local\Temp\codex_prompt_OPS-002_A4.txt
#>
param(
  [Parameter(Mandatory = $true)][ValidatePattern('^[A-Z]+(-[A-Z0-9]+)+$')][string]$FeatureId,
  [Parameter(Mandatory = $true)][ValidateRange(1, 4)][int]$Attempt,
  [Parameter(Mandatory = $true)][string]$PromptFile,
  [string]$OutDir = (Join-Path $env:TEMP 'anchorage-codex-review'),
  [string]$Model = 'gpt-6.2-sol'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'launcher-common.ps1')
$repo = Get-RepoRoot $PSScriptRoot

if ($Model -ne 'gpt-6.2-sol') { throw "Model is pinned to gpt-6.2-sol (owner decision 2026-11-22). Change this script, not the call." }
if (-not (Test-Path -LiteralPath $PromptFile -PathType Leaf)) { throw "PromptFile not found: $PromptFile" }
$PromptFile = (Resolve-Path -LiteralPath $PromptFile).Path
Assert-Outside $PromptFile $repo 'PromptFile'
$OutDir = [IO.Path]::GetFullPath($OutDir)
[void][IO.Directory]::CreateDirectory($OutDir)
Assert-Outside $OutDir $repo 'OutDir'

# one reservation per FeatureId + attempt, never reused (Codex A4 #10). The ledger lives in a FIXED
# place, independent of -OutDir, so changing -OutDir cannot re-reserve an attempt (PR #3 review).
$ledger = Join-Path $env:LOCALAPPDATA 'anchorage-smash-studio\codex-reservations'
[void][IO.Directory]::CreateDirectory($ledger)
Assert-Outside $ledger $repo 'Reservation ledger'
$reservation = Join-Path $ledger ("{0}-A{1}.reserved" -f $FeatureId, $Attempt)
try { New-ExclusiveFile $reservation ([Text.Encoding]::UTF8.GetBytes((Get-Date -Format o))) }
catch { throw "Attempt $FeatureId-A$Attempt was already reserved ($reservation). Use the next attempt number (cap 4)." }
$run = New-RunDirectory $OutDir ("{0}_A{1}" -f $FeatureId, $Attempt)
$result = Join-Path $run 'result.md'; $log = Join-Path $run 'stdout.log'; $err = Join-Path $run 'stderr.log'

$codex = Get-ChildItem -Path (Join-Path $env:USERPROFILE '.cursor\extensions') -Filter codex.exe -Recurse -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match 'openai\.chatgpt-[^\\]+\\bin\\windows-x86_64\\codex\.exe$' } |
  Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $codex) { throw 'codex.exe not found under ~/.cursor/extensions/openai.chatgpt-*/bin/windows-x86_64/' }

# switch off user-level MCP servers; fail closed on definitions this parser does not understand (A4 #5)
$projectServers = @('Roblox_Studio', 'blender', 'clusterControl')
$userConfig = Join-Path $env:USERPROFILE '.codex\config.toml'
$disable = @()
if (Test-Path -LiteralPath $userConfig) {
  $names = @()
  $nameRx = '(?:"([^"]*)"|''([^'']*)''|([A-Za-z0-9_-]+))'
  foreach ($line in Get-Content -LiteralPath $userConfig -Encoding UTF8) {
    # drop a trailing comment on a table header: `[mcp_servers.extra] # local server` (PR #3 review)
    $t = ($line -replace '^(\s*\[[^\]#]*\]\]?)\s*#.*$', '$1').Trim()
    if ($t -notmatch 'mcp_servers') { continue }
    if ($t -match ('^\[\s*mcp_servers\s*\.\s*' + $nameRx + '\s*\]$')) {
      $n = @($Matches[1], $Matches[2], $Matches[3]) | Where-Object { $_ } | Select-Object -First 1
      if ($n -notmatch '^[A-Za-z0-9_-]+$') { throw "Cannot safely disable MCP server '$n' in $userConfig (unusual name). Stopping." }
      $names += $n
    } elseif ($t -match ('^\[\s*mcp_servers\s*\.\s*' + $nameRx + '\s*\.\s*[A-Za-z0-9_."''-]+\s*\]$')) {
      # a sub-table such as [mcp_servers.x.tools.y] / [mcp_servers.x.env]; in TOML it also defines
      # server x even without a [mcp_servers.x] header, so x is disabled too
      $n = @($Matches[1], $Matches[2], $Matches[3]) | Where-Object { $_ } | Select-Object -First 1
      if ($n -notmatch '^[A-Za-z0-9_-]+$') { throw "Cannot safely disable MCP server '$n' in $userConfig (unusual name). Stopping." }
      $names += $n
    } elseif ($t -match '^\s*#') {
      continue  # a comment line that mentions mcp_servers
    } elseif ($t -match '^\[' -or $t -match '^mcp_servers\s*[.=]') {
      # [mcp_servers], [[mcp_servers...]], dotted root keys, odd spacing: not understood -> stop
      throw "Unsupported MCP definition form in ${userConfig}: '$t'. Stopping (fail closed)."
    }
  }
  foreach ($n in ($names | Sort-Object -Unique)) {
    if ($projectServers -notcontains $n) { $disable += @('-c', "mcp_servers.$n.enabled=false") }
  }
}

# controlled child environment
Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue

$argList = @('exec', '-m', $Model, '-s', 'read-only', '--ephemeral') + $disable +
  @('-C', "`"$repo`"", '-o', "`"$result`"", '-')
$headSha = (& git -C $repo rev-parse HEAD) 2>$null
$exit = $null
try {
  $p = Start-Process -FilePath $codex.FullName -ArgumentList $argList -WorkingDirectory $repo `
    -RedirectStandardInput $PromptFile -RedirectStandardOutput $log -RedirectStandardError $err `
    -NoNewWindow -Wait -PassThru
  $exit = $p.ExitCode
} catch {
  $exit = -1
  Set-Content -LiteralPath (Join-Path $run 'launcher-error.txt') -Value $_.ToString() -Encoding UTF8
}

[ordered]@{
  feature_id = $FeatureId; attempt = $Attempt; reservation = $reservation; run_dir = $run
  model = $Model; sandbox = 'read-only'
  disabled_user_mcp_servers = @($disable | Where-Object { $_ -ne '-c' })
  head = $headSha; codex = $codex.FullName; prompt_file = $PromptFile; prompt_sha256 = (Get-Sha $PromptFile)
  exit_code = $exit
  result = $result; result_sha256 = (Get-Sha $result)
  log = $log; log_sha256 = (Get-Sha $log); stderr = $err; stderr_sha256 = (Get-Sha $err)
  missing = @(@($result, $log, $err) | Where-Object { -not (Test-Path -LiteralPath $_) })
} | ConvertTo-Json
exit $exit
