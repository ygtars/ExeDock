# Windows tarafini hazirlar; tekrar calistirmak zararsiz
New-Item C:\nx, C:\nx\simge, C:\Gelen -ItemType Directory -Force | Out-Null
$a = New-ScheduledTaskAction -Execute powershell.exe -Argument '-NoProfile -ExecutionPolicy Bypass -File C:\nx\bos.ps1'
$t = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)
Register-ScheduledTask nx-bos -Action $a -Trigger $t -User SYSTEM -RunLevel Highest -Force | Out-Null
if (-not (Test-Path C:\nx\temel.txt)) { & C:\nx\liste.ps1 -Temel }
New-Item HKLM:\SOFTWARE\Policies\Microsoft\Windows\DWM -Force | Out-Null; Set-ItemProperty HKLM:\SOFTWARE\Policies\Microsoft\Windows\DWM DisallowAnimations 1 -Type DWord
'13' | Set-Content C:\nx\surum
