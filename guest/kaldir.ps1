# kaldir.ps1 -B64 <kisayol yolu> [-Bul]: programin kendi kaldiricisini bulur, kullanici oturumunda acar
param([string]$B64, [switch]$Bul)
$l = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($B64))
if (-not (Test-Path -LiteralPath $l)) { 'YOK'; exit }
$x = [Environment]::ExpandEnvironmentVariables((New-Object -ComObject WScript.Shell).CreateShortcut($l).TargetPath); $ad = [IO.Path]::GetFileNameWithoutExtension($l)
function Ayir($k) { if ($k -match '^\s*"([^"]+)"\s*(.*)$' -or $k -match '^\s*(.+?\.exe)\s*(.*)$') { @($matches[1], $matches[2]) } }
function Altinda($dizin) { $d = "$dizin".Trim('" ').TrimEnd('\'); $d.Length -gt 3 -and $d -notmatch '^[a-z]:\\(windows(\\.*)?|program files( \(x86\))?|programdata)$' -and $x.StartsWith("$d\", 'OrdinalIgnoreCase') }
$sid = (New-Object Security.Principal.NTAccount "$env:COMPUTERNAME\test").Translate([Security.Principal.SecurityIdentifier]).Value
$aday = foreach ($r in 'HKLM:\SOFTWARE','HKLM:\SOFTWARE\WOW6432Node',"Registry::HKEY_USERS\$sid\SOFTWARE") {
  Get-ItemProperty "$r\Microsoft\Windows\CurrentVersion\Uninstall\*" -EA 0 | ? { $_.UninstallString -and -not $_.SystemComponent -and -not $_.ParentKeyName } | % {
    $u = Ayir $_.UninstallString; $msi = $_.PSChildName -match '^\{[0-9A-F-]{36}\}$' -and $_.UninstallString -match 'msiexec'; $p = 0
    if ("$($_.DisplayIcon)".Trim('"') -replace '",?-?\d*$|,-?\d+$' -eq $x) { $p = 4 }
    elseif (Altinda $_.InstallLocation) { $p = 3 } elseif (-not $msi -and $u -and (Altinda (Split-Path $u[0]))) { $p = 2 } elseif ($_.DisplayName -eq $ad) { $p = 1 }
    if ($p) { [pscustomobject]@{ P = $p; Ad = $_.DisplayName; Exe = $(if ($msi) { 'C:\Windows\System32\msiexec.exe' } else { $u[0] }); Arg = $(if ($msi) { "/x $($_.PSChildName)" } else { $u[1] }) } }
  } }
$en = @($aday | sort P -Descending); if ($en) { $en = @($en | ? P -eq $en[0].P | sort Exe,Arg -Unique) }
if ($en.Count -ne 1 -or -not (Test-Path -LiteralPath $en[0].Exe)) { 'BULUNAMADI'; exit }
if ($Bul) { "BULUNDU $($en[0].Ad) | $($en[0].Exe) | $($en[0].Arg)"; exit }
$q = @{ Execute = '"' + $en[0].Exe + '"' }; if ($en[0].Arg) { $q.Argument = $en[0].Arg }
$n = 'nx-kaldir-' + [guid]::NewGuid().ToString('N').Substring(0,8)
Register-ScheduledTask $n -Action (New-ScheduledTaskAction @q) -Principal (New-ScheduledTaskPrincipal -UserId "$env:COMPUTERNAME\test" -LogonType Interactive -RunLevel Highest) -Settings (New-ScheduledTaskSettingsSet -ExecutionTimeLimit 0) | Out-Null
Start-ScheduledTask $n; Start-Sleep 2; Unregister-ScheduledTask $n -Confirm:$false; 'ACILDI'
