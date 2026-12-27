$t = (Get-CimInstance -Namespace root\cimv2\TerminalServices Win32_TSGeneralSetting -Filter "TerminalName='RDP-Tcp'").SSLCertificateSHA1Hash
$c = Get-ChildItem 'Cert:\LocalMachine\Remote Desktop','Cert:\LocalMachine\My' | ? Thumbprint -eq $t | select -First 1
[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($c.RawData)).Replace('-','').ToLower()
