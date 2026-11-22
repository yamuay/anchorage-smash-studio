# Local diagnostics only. No installs, Git writes, MCP startup, or Studio changes.
# Windows PowerShell: powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-environment.ps1 -Build
# ExecutionPolicy applies to that process only; no persistent policy changes.
[CmdletBinding()]
param([switch]$Build)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$checks = [System.Collections.Generic.List[object]]::new()
function Record-Check($Name, $Result, $Detail) {
    $checks.Add([pscustomobject]@{ check = $Name; result = $Result; detail = $Detail })
}
function Check-LocalFile($Name, $Path) {
    try {
        if (Test-Path -LiteralPath $Path -PathType Leaf) { Record-Check $Name 'PASS' 'File exists; connection not tested.' }
        else { Record-Check $Name 'FAIL' 'Configured file not found.' }
    } catch { Record-Check $Name 'NOT RUN' 'Cannot inspect configured file with current permissions.' }
}

Push-Location $repoRoot
try {
    $branch = & git branch --show-current
    if ($LASTEXITCODE -ne 0) { throw 'Cannot read Git branch.' }
    $head = & git rev-parse HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Cannot read Git HEAD.' }
    if (!$branch -or $branch -in @('main', 'master')) {
        Record-Check 'Feature branch' 'FAIL' 'Human must select a feature branch before editing.'
    } else { Record-Check 'Feature branch' 'PASS' $branch }
    $changes = @(& git status --porcelain)
    if ($LASTEXITCODE -ne 0) { throw 'Cannot read working tree.' }
    Record-Check 'Working tree inventory' 'PASS' "$($changes.Count) changed/untracked entries; inspect git status before editing."

    $configs = @{}
    foreach ($path in @('.mcp.json', '.cursor/mcp.json')) {
        try {
            $config = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
            if (!$config.mcpServers) { throw 'Missing mcpServers.' }
            $configs[$path] = $config.mcpServers
            Record-Check "$path JSON" 'PASS' 'Parsed mcpServers; no credentials printed.'
        } catch { Record-Check "$path JSON" 'FAIL' 'Cannot parse MCP server configuration.' }
    }
    foreach ($name in @('Roblox_Studio', 'blender')) {
        $entries = @()
        foreach ($path in @('.mcp.json', '.cursor/mcp.json')) {
            $servers = $configs[$path]
            $server = if ($servers) { $servers.$name } else { $null }
            if (!$server -or !$server.command) {
                Record-Check "$path / $name" 'FAIL' 'Missing server command.'
                continue
            }
            # Clients may omit stdio, empty env, and empty args. Compare their
            # launch settings rather than JSON property order or optional defaults.
            $environment = [ordered]@{}
            if ($server.env) {
                foreach ($key in @($server.env.PSObject.Properties.Name | Sort-Object)) {
                    $environment[$key] = $server.env.$key
                }
            }
            $launch = [ordered]@{
                type = $(if ($server.type) { $server.type } else { 'stdio' })
                command = $server.command
                args = @($server.args | Where-Object { $null -ne $_ })
                env = $environment
                disabled = ($server.disabled -eq $true)
            }
            $entries += ($launch | ConvertTo-Json -Depth 20 -Compress)
            if ($server.disabled -eq $true) { Record-Check "$path / $name enabled" 'NOT RUN' 'Server is disabled.' }
            if ($name -eq 'Roblox_Studio') {
                if ($server.command -ne 'cmd.exe' -or @($server.args).Count -ne 2 -or $server.args[0] -ne '/c') {
                    Record-Check "$path / $name launcher" 'FAIL' 'Unexpected launcher; inspect configuration manually.'
                } else { Check-LocalFile "$path / $name launcher" $server.args[1] }
            } else { Check-LocalFile "$path / $name executable" $server.command }
        }
        if ($entries.Count -eq 2 -and $entries[0] -ceq $entries[1]) {
            Record-Check "$name shared configuration" 'PASS' 'Claude and Cursor definitions match.'
        } else { Record-Check "$name shared configuration" 'FAIL' 'Definitions missing or different; inspect without printing secrets.' }
    }

    $rojo = Get-Command rojo -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $rojoPath = if ($rojo) { $rojo.Source } else { Join-Path $env:USERPROFILE 'tools/rojo/rojo.exe' }
    $rojoReady = $false
    if (Test-Path -LiteralPath $rojoPath -PathType Leaf) {
        $version = (& $rojoPath --version | Out-String).Trim()
        $versionExit = $LASTEXITCODE
        $pin = [regex]::Match((Get-Content rokit.toml -Raw -Encoding UTF8), 'rojo-rbx/rojo@([^"\s]+)').Groups[1].Value
        $rojoReady = $versionExit -eq 0 -and $pin -and $version -eq "Rojo $pin"
        if ($rojoReady) { Record-Check 'Rojo version' 'PASS' $version }
        else { Record-Check 'Rojo version' 'FAIL' 'Version does not match rokit.toml or command failed.' }
    } else { Record-Check 'Rojo version' 'FAIL' 'Rojo not on PATH or at the documented user-local location.' }

    if ($Build -and $rojoReady) {
        $buildPath = Join-Path ([IO.Path]::GetTempPath()) ("smash-env-{0}.rbxl" -f [guid]::NewGuid())
        $buildLog = (& $rojoPath build default.project.json -o $buildPath 2>&1 | Out-String).Trim()
        $buildExit = $LASTEXITCODE
        if ($buildExit -eq 0 -and (Test-Path -LiteralPath $buildPath -PathType Leaf)) {
            Record-Check 'Rojo build' 'PASS' "Output: $buildPath; $buildLog"
        } else { Record-Check 'Rojo build' 'FAIL' $buildLog }
    } else { Record-Check 'Rojo build' 'NOT RUN' 'Requires -Build and matching Rojo version.' }

    foreach ($name in @('RobloxStudioBeta', 'rojo')) {
        $running = @(Get-Process -Name $name -ErrorAction SilentlyContinue)
        if ($running.Count) { Record-Check "$name process" 'PASS' 'Process exists; target and connection not verified.' }
        else { Record-Check "$name process" 'NOT RUN' 'No process observed.' }
    }
    foreach ($name in @('Studio MCP connection/playtest', 'Local Server 2-4 players', 'Physical phone', 'Independent review')) {
        Record-Check $name 'NOT RUN' 'Separate evidence required; this script cannot verify this check.'
    }
    $report = [ordered]@{
        checked_at = [DateTimeOffset]::UtcNow.ToOffset([TimeSpan]::FromHours(9)).ToString('o')
        branch = $branch
        head = $head
        checks = @($checks.ToArray())
    }
    $report | ConvertTo-Json -Depth 6
    if (@($checks | Where-Object result -eq 'FAIL').Count) { exit 1 }
} finally { Pop-Location }
