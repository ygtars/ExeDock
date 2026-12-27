# 30 dakika bagli oturum yoksa Windows'u kapat (RAM LLM'e donsun)
$f = 'C:\nx\son-bagli'
$boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
if ((qwinsta) -match 'rdp-tcp#\d+') { Get-Date -Format o | Set-Content $f; exit }
$son = $boot
if (Test-Path $f) { $d = [datetime](Get-Content $f); if ($d -gt $boot) { $son = $d } }
if (((Get-Date) - $son).TotalMinutes -ge 30) { shutdown /s /t 0 }
