# Shared helpers for the trusted launchers (run-codex-review.ps1, run-grok-critique.ps1). OPS-002 A4.
# Dot-sourced by those scripts only.

function Get-RepoRoot([string]$scriptRoot) {
  return (Resolve-Path (Join-Path $scriptRoot '..')).Path.TrimEnd('\')
}

# Reject a path if it or any existing ancestor is a reparse point (junction / symlink): the spelling
# could then hide a location inside the repository (Codex A4 #6).
function Assert-NoReparsePoint([string]$path) {
  $cur = [IO.Path]::GetFullPath($path)
  while ($cur) {
    if (Test-Path -LiteralPath $cur) {
      $item = Get-Item -LiteralPath $cur -Force
      if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Refusing a path through a junction/symlink: $cur"
      }
    }
    $parent = Split-Path -Path $cur -Parent
    if (-not $parent -or $parent -eq $cur) { break }
    $cur = $parent
  }
}

function Test-Inside([string]$path, [string]$dir) {
  $p = [IO.Path]::GetFullPath($path).TrimEnd('\')
  return ($p -eq $dir) -or $p.StartsWith($dir + '\', [StringComparison]::OrdinalIgnoreCase)
}

function Assert-Outside([string]$path, [string]$repo, [string]$what) {
  Assert-NoReparsePoint $path
  if (Test-Inside $path $repo) { throw "$what must be outside the repository: $path" }
}

# Atomically create a new, never-reused file (FileMode.CreateNew fails if it exists).
function New-ExclusiveFile([string]$path, [byte[]]$bytes) {
  $fs = [IO.File]::Open($path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
  try { if ($bytes) { $fs.Write($bytes, 0, $bytes.Length) } } finally { $fs.Dispose() }
}

# A fresh run directory whose name cannot collide (GUID) plus an exclusive marker file in it.
function New-RunDirectory([string]$outDir, [string]$prefix) {
  $dir = Join-Path $outDir ("{0}_{1}_{2}" -f $prefix, (Get-Date -Format 'yyyyMMdd-HHmmss'), [guid]::NewGuid().ToString('N'))
  [void][IO.Directory]::CreateDirectory($dir)
  New-ExclusiveFile (Join-Path $dir '.run') ([Text.Encoding]::UTF8.GetBytes((Get-Date -Format o)))
  return $dir
}

function Get-Sha([string]$f) {
  if ($f -and (Test-Path -LiteralPath $f)) { return (Get-FileHash -Algorithm SHA256 -LiteralPath $f).Hash.ToLower() }
  return $null
}
