<#
.SYNOPSIS
  Trusted launcher for one Grok critique of a SANITIZED SUMMARY (OPS-002). The only way Claude may
  start Grok (.claude/hooks/guard.py refuses direct `grok` launches).

.DESCRIPTION
  - The prompt file must be OUTSIDE the repository, at most 16000 characters, start with the line
    "# SANITIZED SUMMARY" and contain no code fences. (A speed bump, not proof: Claude must still
    write a summary with no source code, secrets, child/parent data or unpublished place ids.)
  - Runs in a fresh, empty folder outside the repository (so .grok/config.toml, .claude settings
    and project files are not loaded) with GROK_CLAUDE/CURSOR/CODEX_MCPS_ENABLED=false (so no
    user-level MCP servers from ~/.claude.json, ~/.cursor/mcp.json or Codex are imported),
    --permission-mode default, --max-turns 1, no web search, no subagents, no memory.
  - Writes nothing inside the repository. Prints a JSON summary with SHA-256 hashes.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts/run-grok-critique.ps1 -PromptFile C:\Users\me\AppData\Local\Temp\grok_summary.md
#>
param(
  [Parameter(Mandatory = $true)][string]$PromptFile,
  [string]$OutDir = (Join-Path $env:TEMP 'anchorage-grok-critique')
)
$ErrorActionPreference = 'Stop'

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path.TrimEnd('\')
function Test-Inside([string]$path, [string]$dir) {
  $p = [IO.Path]::GetFullPath($path).TrimEnd('\')
  return ($p -eq $dir) -or $p.StartsWith($dir + '\', [StringComparison]::OrdinalIgnoreCase)
}

if (-not (Test-Path -LiteralPath $PromptFile -PathType Leaf)) { throw "PromptFile not found: $PromptFile" }
$PromptFile = (Resolve-Path -LiteralPath $PromptFile).Path
if (Test-Inside $PromptFile $repo) { throw "PromptFile must be outside the repository: $PromptFile" }
$text = Get-Content -Raw -Encoding UTF8 -LiteralPath $PromptFile
if ($text.Length -gt 16000) { throw "PromptFile is $($text.Length) chars; a sanitized summary must be <= 16000." }
if (-not $text.TrimStart().StartsWith('# SANITIZED SUMMARY')) { throw 'PromptFile must start with the line "# SANITIZED SUMMARY".' }
if ($text -match '```') { throw 'PromptFile contains a code fence; send a summary, not code.' }

$OutDir = [IO.Path]::GetFullPath($OutDir)
if (Test-Inside $OutDir $repo) { throw "OutDir must be outside the repository: $OutDir" }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$empty = Join-Path $OutDir "empty_$stamp"
if (Test-Path -LiteralPath $empty) { throw "Refusing to reuse $empty" }
New-Item -ItemType Directory -Force -Path $empty | Out-Null
$result = Join-Path $OutDir "grok_$stamp.json"; $err = Join-Path $OutDir "grok_$stamp.stderr.log"

$grok = Join-Path $env:USERPROFILE '.grok\bin\grok.exe'
if (-not (Test-Path -LiteralPath $grok)) { throw "grok.exe not found: $grok" }

# controlled child environment: no user-level MCP servers imported from other tools
$env:GROK_CLAUDE_MCPS_ENABLED = 'false'
$env:GROK_CURSOR_MCPS_ENABLED = 'false'
$env:GROK_CODEX_MCPS_ENABLED = 'false'

$argList = @('--prompt-file', "`"$PromptFile`"", '--output-format', 'json', '--cwd', "`"$empty`"",
  '--max-turns', '1', '--permission-mode', 'default', '--disable-web-search', '--no-subagents', '--no-memory')
$p = Start-Process -FilePath $grok -ArgumentList $argList -WorkingDirectory $empty `
  -RedirectStandardOutput $result -RedirectStandardError $err -NoNewWindow -Wait -PassThru

function Get-Sha([string]$f) { if (Test-Path -LiteralPath $f) { (Get-FileHash -Algorithm SHA256 -LiteralPath $f).Hash.ToLower() } else { $null } }
$leftovers = @(Get-ChildItem -Force -LiteralPath $empty -ErrorAction SilentlyContinue).Count
[ordered]@{
  prompt_file = $PromptFile; prompt_sha256 = (Get-Sha $PromptFile); prompt_chars = $text.Length
  cwd = $empty; files_created_in_cwd = $leftovers; exit_code = $p.ExitCode
  result = $result; result_sha256 = (Get-Sha $result); stderr = $err; stderr_sha256 = (Get-Sha $err)
} | ConvertTo-Json
exit $p.ExitCode
