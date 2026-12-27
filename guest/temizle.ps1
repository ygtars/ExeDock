# Gereksiz dosyalar: Mac'ten gonderilmis kurulumlar (.exe/.msi), gecici dosyalar, inmis Windows guncellemeleri.
# -Sil yoksa yalniz toplar. Kurulu programlara ve gonderilen diger belgelere dokunmaz. Cikti: "BOYUT <bayt>" ya da "KURULUM"
param([switch]$Sil)
if (Get-Process msiexec, dism -EA 0 | ? { $_.SessionId -gt 0 }) { 'KURULUM'; exit }
$calisan = @(Get-Process | % { $_.Path } | ? { $_ })
$wu = 'C:\Windows\SoftwareDistribution\Download'
$l = @(Get-ChildItem C:\Gelen -Recurse -File -Force -EA 0 | ? { $_.Extension -in '.exe', '.msi' })
$l += @(Get-ChildItem C:\Users\test\AppData\Local\Temp, C:\Windows\Temp -Force -EA 0 | ? { $_.Name -notmatch '^\d+$' }) # sayi adli klasorler acik oturumlarin
$l += @(Get-ChildItem $wu -Force -EA 0)
$l = @($l | ? { $y = $_.FullName; -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and -not ($calisan | ? { $_ -eq $y -or $_.StartsWith("$y\", 'OrdinalIgnoreCase') }) })
function Boy($o) { if ($o.PSIsContainer) { [long](Get-ChildItem -LiteralPath $o.FullName -Recurse -File -Force -EA 0 | measure Length -Sum).Sum } elseif (Test-Path -LiteralPath $o.FullName) { [long]$o.Length } else { [long]0 } }
$once = [long]0; $l | % { $once += Boy $_ }
if (-not $Sil) { "BOYUT $once"; exit }
$s = Get-Service wuauserv; $acikti = $s.Status -eq 'Running'; if ($acikti) { Stop-Service wuauserv -Force -EA 0 }
foreach ($o in $l) { if ($o.PSIsContainer) { cmd /c rd /s /q "$($o.FullName)" 2>$null } else { Remove-Item -LiteralPath $o.FullName -Force -EA 0 } } # rd baglantili klasorlerin icine girmez
if ($acikti) { Start-Service wuauserv -EA 0 }
Get-ChildItem C:\Gelen -Directory -EA 0 | ? { -not (Get-ChildItem $_.FullName -Force) } | Remove-Item -Force -EA 0
$kalan = [long]0; $l | % { if (Test-Path -LiteralPath $_.FullName) { $kalan += Boy $_ } }
Optimize-Volume -DriveLetter C -ReTrim -EA 0 | Out-Null # bosalan yer sunucuya doner
"BOYUT $($once - $kalan)"
