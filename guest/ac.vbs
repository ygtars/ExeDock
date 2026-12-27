p = WScript.Arguments(0)
Set f = CreateObject("Scripting.FileSystemObject")
CreateObject("Shell.Application").ShellExecute p, "", f.GetParentFolderName(p), "open", 1
