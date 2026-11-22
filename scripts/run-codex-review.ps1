<#
.SYNOPSIS
  Trusted launcher for one Codex review (OPS-002 /team-cycle). The only way Claude may start Codex
  (.claude/hooks/guard.py refuses direct `codex` launches).

.DESCRIPTION
  Pins: model gpt-6.2-sol, `-s read-only`, `--ephemeral`, project directory = this repository,
  prompt on stdin from a file OUTSIDE the repository, a unique per-attempt result/log path OUTSIDE
  the repository, and a child environment without CODEX_HOME (so no alternative Codex config is
  loaded). Codex's MCP tools come from .codex/config.toml (read-only enabled_tools only).
  Writes nothing inside the repository. Prints a JSON summary (paths, exit code, SHA-256 hashes).

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts/run-codex-review.ps1 -FeatureId OPS-002 -Attempt 4 -PromptFile C:\Users\me\AppData\Local\Temp\codex_prompt_OPS-002_a4.txt
#>
param(
  [Parameter(Mandatory = $true)][ValidatePattern('^[A-Z]+(-[A-Z0-9]+)+$')][string]$FeatureId,
  [Parameter(Mandatory = $true)][ValidateRange(1, 4)][int]$Attempt,
  [Parameter(Mandatory = $true)][string]$PromptFile,
  [string]$OutDir = (Join-Path $env:TEMP 'anchorage-codex-review'),
  [string]$Model = 'gpt-6.2-sol'
)
$ErrorActionPreference = 'Stop'

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path.TrimEnd('\')
function Test-Inside([string]$path, [string]$dir) {
  $p = [IO.Path]::GetFullPath($path).TrimEnd('\')
  return ($p -eq $dir) -or $p.StartsWith($dir + '\', [StringComparison]::OrdinalIgnoreCase)
}

if ($Model -ne 'gpt-6.2-sol') { throw "Model is pinned to gpt-6.2-sol (owner decision 2026-11-22). Change this script, not the call." }
if (-not (Test-Path -LiteralPath $PromptFile -PathType Leaf)) { throw "PromptFile not found: $PromptFile" }
$PromptFile = (Resolve-Path -LiteralPath $PromptFile).Path
if (Test-Inside $PromptFile $repo) { throw "PromptFile must be outside the repository: $PromptFile" }
$OutDir = [IO.Path]::GetFullPath($OutDir)
if (Test-Inside $OutDir $repo) { throw "OutDir must be outside the repository: $OutDir" }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$codex = Get-ChildItem -Path (Join-Path $env:USERPROFILE '.cursor\extensions') -Filter codex.exe -Recurse -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match 'openai\.chatgpt-[^\\]+\\bin\\windows-x86_64\\codex\.exe$' } |
  Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $codex) { throw 'codex.exe not found under ~/.cursor/extensions/openai.chatgpt-*/bin/windows-x86_64/' }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$base = Join-Path $OutDir ("{0}_attempt{1}_{2}" -f $FeatureId, $Attempt, $stamp)
$result = "$base.md"; $log = "$base.log"; $err = "$base.stderr.log"
foreach ($f in @($result, $log, $err)) { if (Test-Path -LiteralPath $f) { throw "Refusing to overwrite $f" } }

# controlled child environment
Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue

# user-level MCP servers (e.g. playwright, node_repl in ~/.codex/config.toml) are switched off for
# this run; only the project servers from .codex/config.toml (read-only tools) remain
$projectServers = @('Roblox_Studio', 'blender', 'clusterControl')
$userConfig = Join-Path $env:USERPROFILE '.codex\config.toml'
$disable = @()
if (Test-Path -LiteralPath $userConfig) {
  $names = Select-String -LiteralPath $userConfig -Pattern '^\[mcp_servers\.([A-Za-z0-9_-]+)\]\s*$' |
    ForEach-Object { $_.Matches[0].Groups[1].Value } | Sort-Object -Unique
  foreach ($n in $names) { if ($projectServers -notcontains $n) { $disable += @('-c', "mcp_servers.$n.enabled=false") } }
}

$argList = @('exec', '-m', $Model, '-s', 'read-only', '--ephemeral') + $disable +
  @('-C', "`"$repo`"", '-o', "`"$result`"", '-')
$headSha = (& git -C $repo rev-parse HEAD) 2>$null
$p = Start-Process -FilePath $codex.FullName -ArgumentList $argList -WorkingDirectory $repo `
  -RedirectStandardInput $PromptFile -RedirectStandardOutput $log -RedirectStandardError $err `
  -NoNewWindow -Wait -PassThru

function Get-Sha([string]$f) { if (Test-Path -LiteralPath $f) { (Get-FileHash -Algorithm SHA256 -LiteralPath $f).Hash.ToLower() } else { $null } }
[ordered]@{
  feature_id = $FeatureId; attempt = $Attempt; model = $Model; sandbox = 'read-only'
  disabled_user_mcp_servers = @($disable | Where-Object { $_ -ne '-c' })
  head = $headSha; codex = $codex.FullName; prompt_file = $PromptFile; prompt_sha256 = (Get-Sha $PromptFile)
  exit_code = $p.ExitCode
  result = $result; result_sha256 = (Get-Sha $result)
  log = $log; log_sha256 = (Get-Sha $log); stderr = $err; stderr_sha256 = (Get-Sha $err)
} | ConvertTo-Json
exit $p.ExitCode
