param([switch]$Temel)
$k = 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs','C:\Users\test\AppData\Roaming\Microsoft\Windows\Start Menu\Programs','C:\Users\test\Desktop','C:\Users\Public\Desktop'
$l = Get-ChildItem $k -Recurse -Filter *.lnk -EA 0
if ($Temel) { $l.FullName | Set-Content C:\nx\temel.txt -Encoding UTF8; exit }
$t = @(Get-Content C:\nx\temel.txt -Encoding UTF8)
Add-Type -AssemblyName System.Drawing
Add-Type 'using System;using System.Runtime.InteropServices;public class I{[DllImport("user32.dll",CharSet=CharSet.Unicode)]public static extern uint PrivateExtractIcons(string f,int i,int x,int y,IntPtr[] h,uint[] d,uint n,uint fl);}'
$sh = New-Object -ComObject WScript.Shell; $gor = @{}
foreach ($f in $l) {
  if ($t -contains $f.FullName -and $f.BaseName -notin 'Notepad','Paint','Snipping Tool','Wordpad','Character Map') { continue }
  $s = $sh.CreateShortcut($f.FullName); $x = $s.TargetPath
  if ($x -notlike '*.exe' -or $f.BaseName -match 'uninstall|kald.r|unins' -or $x -match 'unins\w*\.exe$' -or $gor[$x + $s.Arguments]) { continue }
  $gor[$x + $s.Arguments] = 1
  $id = [BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($f.FullName))).Replace('-','').ToLower()
  $png = "C:\nx\simge\$id.png"
  if (-not (Test-Path $png)) { try {
    $src = $x; $ix = 0
    if ($s.IconLocation -match '^(.+),(-?\d+)$') { $src = [Environment]::ExpandEnvironmentVariables($matches[1]); $ix = [int]$matches[2] }
    $h = New-Object IntPtr[] 1; $d = New-Object uint32[] 1
    [void][I]::PrivateExtractIcons($src, $ix, 256, 256, $h, $d, 1, 0)
    [Drawing.Icon]::FromHandle($h[0]).ToBitmap().Save($png)
  } catch {} }
  $e = { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($args[0])) }
  "P $id $(& $e $f.BaseName) $(& $e $f.FullName) $(& $e ([Environment]::ExpandEnvironmentVariables($x))) $([int]($t -contains $f.FullName))"
}
