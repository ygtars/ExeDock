param([string]$B64)
$p = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($B64))
if (-not (Test-Path -LiteralPath $p)) { "YOK $p"; exit 1 }
$n = 'nx-ac-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$a = New-ScheduledTaskAction -Execute wscript.exe -Argument ('C:\nx\ac.vbs "' + $p + '"')
$r = New-ScheduledTaskPrincipal -UserId "$env:COMPUTERNAME\test" -LogonType Interactive -RunLevel Highest
$s = New-ScheduledTaskSettingsSet -ExecutionTimeLimit 0
Register-ScheduledTask $n -Action $a -Principal $r -Settings $s | Out-Null
Start-ScheduledTask $n; Start-Sleep 2
Unregister-ScheduledTask $n -Confirm:$false; 'ACILDI'
