Start-Transcript C:\setup.log
$src = Split-Path -Parent $MyInvocation.MyCommand.Path
$v = (Get-Volume | ? { $_.DriveLetter -and (Test-Path "$($_.DriveLetter):\virtio-win-gt-x64.msi") } | select -First 1).DriveLetter
if ($v) {
  Start-Process msiexec -Wait -ArgumentList "/i ${v}:\virtio-win-gt-x64.msi /qn /norestart ADDLOCAL=ALL"
  Start-Process msiexec -Wait -ArgumentList "/i ${v}:\guest-agent\qemu-ga-x86_64.msi /qn /norestart"
}
# RDP, NLA acik kalir
$ts='HKLM:\System\CurrentControlSet\Control\Terminal Server'
Set-ItemProperty $ts fDenyTSConnections 0
Set-ItemProperty "$ts\WinStations\RDP-Tcp" UserAuthentication 1
Enable-NetFirewallRule -DisplayGroup 'Remote Desktop'
# RemoteApp: listede olmayan programlara da izin
$p='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'
New-Item $p -Force | Out-Null
Set-ItemProperty $p fAllowUnlistedRemotePrograms 1 -Type DWord
$a='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Terminal Server\TSAppAllowList'
New-Item $a -Force | Out-Null
Set-ItemProperty $a fDisabledAllowList 1 -Type DWord
Set-TimeZone '@TZ@'
powercfg /h off
Get-ScheduledTask -TaskName ServerManager -ErrorAction SilentlyContinue | Disable-ScheduledTask
# OpenSSH, yalniz anahtar
for ($i=0; $i -lt 5; $i++) {
  try { Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' -ErrorAction Stop; break } catch { $_; Start-Sleep 20 }
}
if (Get-Service sshd -ErrorAction SilentlyContinue) {
  Set-Service sshd -StartupType Automatic; Start-Service sshd
  $k='C:\ProgramData\ssh\administrators_authorized_keys'
  Copy-Item "$src\key.pub" $k -Force
  icacls $k /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F'
  $c='C:\ProgramData\ssh\sshd_config'
  (Get-Content $c) -replace '^#?PasswordAuthentication.*','PasswordAuthentication no' | Set-Content $c
  if (-not (Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -DisplayName 'OpenSSH' -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow }
  Restart-Service sshd
}
Remove-Item C:\Windows\Panther\unattend.xml -ErrorAction SilentlyContinue
'done' | Set-Content C:\setup.done
Stop-Transcript
Restart-Computer -Force
