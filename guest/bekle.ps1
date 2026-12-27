# Oturumu acik tutar; 30 dakika hic pencere yoksa Windows'u kapatir
$m = New-Object Threading.Mutex($false, 'nx-bekle'); if (-not $m.WaitOne(0)) { exit }
$s = (Get-Process -Id $PID).SessionId; $son = Get-Date
while ($true) {
  $w = Get-Process | ? { $_.SessionId -eq $s -and $_.MainWindowHandle -ne 0 -and $_.Id -ne $PID -and $_.Name -notin 'rdpshell','rdpinit' }
  if ($w) { $son = Get-Date }
  if (((Get-Date) - $son).TotalMinutes -ge 30) { shutdown /s /t 0; exit }
  Start-Sleep 60
}
