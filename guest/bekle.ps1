# Oturumu acik tutar; 30 dakika hic pencere yoksa Windows'u kapatir
# Windows, gorunur pencere kalmayinca RemoteApp baglantisini kesiyor (kurulumlar arada penceresini gizler).
# Bu yuzden hep 1 piksellik bir pencere acik durur; Mac tarafi 'nx-bekle' adli pencereyi gostermez.
$m = New-Object Threading.Mutex($false, 'nx-bekle'); if (-not $m.WaitOne(0)) { exit }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$s = (Get-Process -Id $PID).SessionId; $script:son = Get-Date; $script:bos = 0
$tr = (Get-Culture).Name -like 'tr*'
$f = New-Object Windows.Forms.Form -Property @{ Text = 'nx-bekle'; FormBorderStyle = 'None'; StartPosition = 'Manual'; Location = '0,0'; Size = '1,1'; ShowInTaskbar = $true }
# Kurulum penceresini gizleyip arkada calisirken gorunen kucuk bilgi penceresi
$b = New-Object Windows.Forms.Form -Property @{ Text = 'ExeDock'; FormBorderStyle = 'FixedDialog'; MaximizeBox = $false; StartPosition = 'CenterScreen'; AutoScaleMode = 'Dpi'; ClientSize = '400,96' }
$l = New-Object Windows.Forms.Label -Property @{ Location = '20,18'; Size = '360,24'; Text = $(if ($tr) { "Kurulum arka planda s$([char]0xFC)r$([char]0xFC)yor$([char]0x2026)" } else { "Setup is still working in the background$([char]0x2026)" }) }
$c = New-Object Windows.Forms.ProgressBar -Property @{ Location = '20,52'; Size = '360,18'; Style = 'Marquee' }
$b.Controls.AddRange(@($l, $c)); $script:kapatildi = $false
$yazi = $l.Text
function Durum { # Kurulumun baslattigi Windows ozelligi (or. .NET 3.5) iniyorsa ne kadar indigini yazar
  $d = Get-CimInstance Win32_Process -Filter "Name='dism.exe'" | ? { $_.CommandLine -match 'featurename:(\S+)' } | select -First 1
  if (-not $d) { return $yazi }
  $ad = if ($d.CommandLine -match 'featurename:NetFx3') { '.NET 3.5' } else { 'Windows' }
  $n = Get-Content C:\Windows\Logs\CBS\CBS.log -Tail 1000 -EA 0 | ? { $_ -match '^(\S+ [\d:]+),.*Downloading update \((\d+) of (\d+) bytes\)' -and [datetime]$matches[1] -ge $d.CreationDate.AddSeconds(-2) } | select -Last 1
  if ($n -and $n -match '\((\d+) of (\d+) bytes\)' -and [long]$matches[2] -gt 0) { $a = [math]::Round($matches[1] / 1MB); $z = [math]::Round($matches[2] / 1MB); if ($tr) { "$ad indiriliyor: $a / $z MB" } else { "Downloading ${ad}: $a / $z MB" } }
  elseif ($tr) { "$ad kuruluyor$([char]0x2026)" } else { "Installing $ad$([char]0x2026)" }
}
# Gizli baslatilan surecin ilk Show'unu Windows yok sayar; bu yuzden asagida iki kez gosterilir
$b.add_FormClosing({ $_.Cancel = $true; $script:kapatildi = $true; $b.Hide() })
$t = New-Object Windows.Forms.Timer -Property @{ Interval = 3000 }
$surum = Get-Content C:\nx\surum -EA 0
$t.add_Tick({
  if ((Get-Content C:\nx\surum -EA 0) -ne $surum) { $t.Stop(); $m.ReleaseMutex(); Start-Process wscript.exe C:\nx\bekle.vbs; Stop-Process -Id $PID -Force } # ExeDock guncellendi: yenisi devralir
  $h = Get-Process | ? { $_.SessionId -eq $s }
  if ($h | ? { $_.MainWindowHandle -ne 0 -and $_.Id -ne $PID -and $_.Name -notin 'rdpshell', 'rdpinit' }) { $script:son = Get-Date; $script:bos = 0; $script:kapatildi = $false; if ($b.Visible) { $b.Hide() }; return }
  $script:bos++
  if ($h | ? { $_.Name -in 'msiexec', 'dism' }) { $script:son = Get-Date; if ($script:bos -ge 2 -and -not $b.Visible -and -not $script:kapatildi) { $b.Show(); $b.Hide(); $b.Show() }; if ($b.Visible) { $l.Text = Durum } } elseif ($b.Visible) { $b.Hide() }
  if (((Get-Date) - $script:son).TotalMinutes -ge 30) { if (@((qwinsta) -match 'rdp-tcp#\d+').Count -gt 1) { $script:son = Get-Date; return }; $t.Stop(); shutdown /s /t 0 } # tam masaustu aciksa kapatma
})
$t.Start(); [Windows.Forms.Application]::Run($f)
