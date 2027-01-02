# Install an isolated local copy so switching branches cannot change scheduled code.
param([switch]$Remove)
$ErrorActionPreference = 'Stop'
$name = 'AnchorageSmashStudio-AiUsage'
$data = Join-Path $env:LOCALAPPDATA 'anchorage-smash-studio'
$worker = Join-Path $data 'ai_usage.py'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$arguments = "-I `"$worker`" scan `"$repo`""
$existing = Get-ScheduledTask -TaskPath '\' | Where-Object TaskName -eq $name
if ($existing -and ($existing.Actions.Count -ne 1 -or $existing.Actions[0].Arguments -ne $arguments)) {
  throw 'A different task already uses this name.'
}
if ($Remove) {
  if ($existing) { Unregister-ScheduledTask -TaskName $name -TaskPath '\' -Confirm:$false }
  return
}
$python = (Get-Command pythonw.exe -CommandType Application | Select-Object -First 1).Source
if (-not $python) { throw 'Python 3.11+ with pythonw.exe is required.' }
$action = New-ScheduledTaskAction -Execute $python -Argument $arguments -WorkingDirectory $data
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1)
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 2)
[void][IO.Directory]::CreateDirectory($data)
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'ai_usage.py') -Destination $worker -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'usage_sheets.py') -Destination $data -Force
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force:([bool]$existing) | Out-Null
Start-ScheduledTask -TaskName $name
