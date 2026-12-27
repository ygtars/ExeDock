on m(en, tr)
	if (user locale of (system info)) starts with "tr" then return tr
	return en
end m
on calistir(a, bildir)
	set r to POSIX path of (path to resource "exedock.sh")
	try
		do shell script quoted form of r & " " & a
		if bildir then display notification m("Done.", "Tamam.") with title "ExeDock"
	on error e
		display alert "ExeDock" message e
	end try
end calistir
on boyut(mb)
	set mb to mb as integer
	if mb < 1000 then return (mb as text) & " MB"
	return ((round (mb / 100)) / 10 as text) & " GB"
end boyut
on yerac()
	set r to quoted form of POSIX path of (path to resource "exedock.sh")
	display notification m("Looking for files that are no longer needed…", "Gereksiz dosyalara bakılıyor…") with title "ExeDock"
	try
		set mb to (do shell script r & " yer") as integer
	on error e
		display alert "ExeDock" message e
		return
	end try
	if mb < 1 then
		display alert "ExeDock" message m("There is nothing to clean up.", "Temizlenecek bir şey yok.")
		return
	end if
	set n to m("Cancel", "Vazgeç")
	display dialog m(boyut(mb) & " can be freed in Windows." & return & return & "Deleted: installers you sent (.exe, .msi), temporary files and downloaded updates. Installed programs and the originals on your Mac are not touched.", "Windows'ta " & boyut(mb) & " yer açılabilir." & return & return & "Silinecekler: gönderdiğin .exe ve .msi dosyaları, geçici dosyalar, inmiş güncellemeler. Kurulu programlara ve Mac'indeki asıl dosyalara dokunulmaz.") with title "ExeDock" buttons {n, m("Clean up", "Temizle")} default button 2 cancel button 1
	try
		set mb to (do shell script r & " yersil") as integer
		display notification m(boyut(mb) & " freed.", boyut(mb) & " yer açıldı.") with title "ExeDock"
	on error e
		display alert "ExeDock" message e
	end try
end yerac
on open dosyalar
	set a to "dosya"
	repeat with d in dosyalar
		set a to a & " " & quoted form of POSIX path of d
	end repeat
	calistir(a, false)
end open
on run
	set l to {m("Send file…", "Dosya gönder…"), m("Show programs", "Programları göster"), m("Full desktop", "Tam masaüstü"), m("Free up space", "Yer aç"), m("Shut down Windows", "Windows'u kapat"), m("Back to clean state", "Temiz hale dön")}
	set c to choose from list l with title "ExeDock" with prompt m("What would you like to do?", "Ne yapalım?") default items {item 1 of l} OK button name m("OK", "Tamam") cancel button name m("Cancel", "Vazgeç")
	if c is false then return
	set c to item 1 of c
	if c is item 1 of l then
		open (choose file with prompt m("Files for Windows (.exe and .msi start right away)", "Windows'a gidecek dosyalar (.exe ve .msi hemen açılır)") with multiple selections allowed)
	else if c is item 2 of l then
		calistir("goster", false)
	else if c is item 3 of l then
		calistir("masaustu", false)
	else if c is item 4 of l then
		yerac()
	else if c is item 5 of l then
		calistir("kapat", true)
	else
		set n to m("Cancel", "Vazgeç")
		display dialog m("Everything done in Windows since setup will be deleted, and the added programs will leave your Mac.", "Windows'ta kurulumdan sonra yapılan her şey silinecek, eklenen programlar Mac'ten de kalkacak.") buttons {n, m("Clean", "Temizle")} default button n cancel button n with icon caution
		calistir("temiz", true)
	end if
end run
