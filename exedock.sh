#!/bin/bash
# Talks to the Windows VM. exedock.sh dosya <path>... | baglan | goster | masaustu | yer | yersil | esitle | izle | kapat | temiz
CONF="${EXEDOCK_CONFIG:-$HOME/.config/exedock/config}"
TR=; [[ $(/usr/bin/defaults read -g AppleLanguages 2>/dev/null | sed -n 2p) == *tr* ]] && TR=1
m() { [ "$TR" ] && printf '%s' "$2" || printf '%s' "$1"; } # m <English> <Türkçe>
[ -f "$CONF" ] || { m "ExeDock is not set up yet. Run setup.sh first." "ExeDock henüz kurulmamış. Önce setup.sh çalıştır." >&2; exit 1; }
PORT=13389; COMPUTER=EXEDOCK; SNAPSHOT=clean; KEYBOARD=409; APPS=/Applications/Windows
. "$CONF" # HOST, VM, IP
H="$HOST"; SURUM=13; YUZ=6
R="$(cd "$(dirname "$0")" && pwd)"; UYG="$APPS"; DURUM="$HOME/Library/Application Support/ExeDock"
O=(-o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new)
export LC_ALL=en_US.UTF-8
hata() { echo "$1" >&2; exit 1; }
s() { /usr/bin/ssh -n "${O[@]}" "$H" "$@"; }
w() { local e; e=$(printf '%s' "\$ProgressPreference='SilentlyContinue'; $1" | iconv -t UTF-16LE | base64 | tr -d '\n'); /usr/bin/ssh -n "${O[@]}" -J "$H" "test@$IP" "powershell -NoProfile -ExecutionPolicy Bypass -EncodedCommand $e" | tr -d '\r'; }
kopya() { /usr/bin/scp -q "${O[@]}" -o "ProxyJump=$H" "$@" </dev/null; }
oturum() { w "if ((qwinsta) -match 'rdp-tcp#\\d+\\s+test') {'VAR'}" | grep -q VAR; }
tunel_kapat() { /usr/bin/pkill -f "ssh .*127.0.0.1:$PORT:$IP:3389" || true; }
hazirla() {
  s true || hata "$(m "Cannot reach $HOST. Are you on the right network or VPN?" "$HOST adresine ulaşılamıyor. Ağ ya da VPN bağlı mı?")"
  s '[ "$(LC_ALL=C virsh -c qemu:///system domstate '"$VM"' | head -1)" = running ] || virsh -c qemu:///system start '"$VM"' >/dev/null' || hata "$(m "Windows could not be started." "Windows başlatılamadı.")"
  s "for i in \$(seq 1 60); do nc -z -w 2 $IP 3389 2>/dev/null && nc -z -w 2 $IP 22 2>/dev/null && exit 0; sleep 2; done; exit 1" || hata "$(m "Windows is on but does not respond." "Windows açıldı ama yanıt vermiyor.")"
  /usr/bin/nc -z 127.0.0.1 $PORT 2>/dev/null || /usr/bin/ssh -f -N "${O[@]}" -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -L "127.0.0.1:$PORT:$IP:3389" "$H" >/dev/null 2>&1 </dev/null || hata "$(m "The SSH tunnel could not be opened." "Tünel açılamadı.")"
  if [ "$(w 'Get-Content C:\nx\surum -EA 0')" != "$SURUM" ]; then
    w 'New-Item C:\nx,C:\Gelen -ItemType Directory -Force | Out-Null'; kopya "$R"/guest/* "test@$IP:C:/nx/" || hata "$(m "Windows could not be prepared." "Windows hazırlanamadı.")"
    w '& C:\nx\kur.ps1'; "$R/password.sh" uygula >/dev/null || hata "$(m "The Windows password could not be set." "Windows parolası ayarlanamadı.")"
  fi
}
# Kopyalama penceresi: satırlar 3 numaralı dosyadan Ilerleme'ye gider
BILGI=
bilgi_ac() { local f; f=$(mktemp -u) && mkfifo -m 600 "$f" || return; trap '' PIPE; "$R/Ilerleme" <"$f" >/dev/null 2>&1 & BILGI=$!; exec 3>"$f"; rm -f "$f"; trap 'bilgi B' EXIT; }
bilgi() { [ -n "$BILGI" ] && kill -0 "$BILGI" 2>/dev/null && printf '%s\n' "$*" 2>/dev/null >&3; :; }
kopyala() { # dosya hedef-klasör; kullanıcı vazgeçerse 3
  local n z g p; n=$(basename "$1"); z=$(stat -f %z "$1"); bilgi "K 0 $z $n"
  kopya "$1" "$2" 2>/dev/null 3>&- & p=$!
  while kill -0 $p 2>/dev/null; do
    [ -z "$BILGI" ] || kill -0 "$BILGI" 2>/dev/null || { /usr/bin/pkill -P $p; kill $p 2>/dev/null; return 3; }
    g=$(/usr/sbin/lsof -a -o0 -o -c scp -Fno -- "$1" 2>/dev/null | sed -n 's/^o0t//p' | head -1); [ -n "$g" ] && bilgi "K $g $z $n"; sleep 0.4
  done; wait $p && bilgi "K $z $z $n"
}
IST="$R/Cekirdek"; KAYIT="$HOME/Library/Logs/ExeDock.log"
acik() { /usr/bin/pgrep -xU "$UID" Cekirdek >/dev/null; }
hazir() { acik && grep -q '^HAZIR' "$KAYIT" 2>/dev/null; }
baglan() { # aynı anda açılan programlar tek bağlantıyı paylaşır
  hazir && return; mkdir -p "$DURUM"
  for i in $(seq 1 150); do /usr/bin/shlock -f "$DURUM/kilit" -p $$ && break; sleep 1; done; trap 'rm -f "$DURUM/kilit"; bilgi B' EXIT
  hazir && { rm -f "$DURUM/kilit"; return; }
  hazirla
  local c; c=$(w '& C:\nx\kimlik.ps1' | tr -dc '0-9a-f')
  [ ${#c} = 64 ] || hata "$(m "The identity of Windows could not be verified." "Windows'un kimliği doğrulanamadı.")"
  ( trap '' HUP; /usr/bin/security find-generic-password -a test -s "exedock-$VM" -w | WLOG_LEVEL=ERROR "$IST" --port $PORT --sertifika "$c" --bilgisayar "$COMPUTER" --klavye "$KEYBOARD" >"$KAYIT" 2>&1 ) >/dev/null 2>&1 3>&- &
  for i in $(seq 1 80); do sleep 0.5; grep -q '^HAZIR' "$KAYIT" 2>/dev/null && { sleep 1; rm -f "$DURUM/kilit"; return; }; [ "$i" -gt 6 ] && ! acik && break; done
  hata "$(m "Could not connect to Windows. Details: ~/Library/Logs/ExeDock.log" "Windows'a bağlanılamadı. Ayrıntı: ~/Library/Logs/ExeDock.log")"
}
calistir() { w "& C:\\nx\\ac.ps1 -B64 '$1'" | grep -q ACILDI || hata "$(m "The program was not found in Windows." "Program Windows'ta bulunamadı.")"; }
soru() { # ask before uninstalling; no answer = keep
  local y n; y=$(m Uninstall Kaldır); n=$(m Cancel Vazgeç)
  /usr/bin/osascript -e 'on run a' -e 'activate' -e 'display dialog (item 1 of a) with title "ExeDock" buttons {item 2 of a, item 3 of a} default button 2 cancel button 1 with icon caution giving up after 300' -e 'end run' "$(m "Uninstall “$1” from Windows too?" "“$1” Windows’tan da kaldırılsın mı?")

$(m "If you cancel, the app comes back to your Mac." "Vazgeçersen uygulama Mac’e geri gelir.")" "$n" "$y" 2>/dev/null | grep -q "returned:$y"
}
bildir() { /usr/bin/osascript -e 'on run a' -e 'display notification (item 1 of a) with title "ExeDock"' -e 'end run' "$1" >/dev/null 2>&1; }
# Mac'te silinen uygulama: 0 = şimdilik geri getirme, 1 = geri getir
silinen() { # id ad yol yerlesik
  local b="$DURUM/kaldiriliyor-$1" d
  [ -f "$b" ] && { [ -n "$(find "$b" -mmin -3)" ] && return 0; rm -f "$b"; return 1; } # 3 dk içinde kaldırılmadıysa vazgeçilmiştir
  [ "$SORULDU" = 1 ] && return 0; SORULDU=1
  while read -r d; do case "$d" in "$HOME/.Trash/"*) ;; *) [ -d "$d" ] && return 0;; esac; done < <(/usr/bin/mdfind "kMDItemCFBundleIdentifier == 'io.github.ygtars.exedock.$1'" 2>/dev/null) # silinmemiş, taşınmış
  if [ "$4" = 1 ]; then echo "$1" >> "$DURUM/gizli"; bildir "$(m "$2 is hidden. To bring it back: ExeDock > Show programs" "$2 gizlendi. Geri getirmek için: ExeDock > Programları göster")"; return 0; fi
  soru "$2" || return 1
  d=$( (baglan) 2>&1 ) || { bildir "$(m "$2 could not be removed: $d" "$2 kaldırılamadı: $d")"; return 1; }
  touch "$b"; case "$(w "& C:\\nx\\kaldir.ps1 -B64 '$3'")" in *ACILDI*) return 0;; esac
  rm -f "$b"; bildir "$(m "No uninstaller was found in Windows for $2." "$2 için Windows'ta kaldırma programı bulunamadı.")"; return 1
}
esitle() {
  local satir id ad yol hedef yer g A var=" " SORULDU=0
  mkdir -p "$DURUM"; [ -d "$UYG" ] || rm -f "$DURUM/gorulen"
  satir=$(w "if ((Get-Content C:\\nx\\surum -EA 0) -eq '$SURUM') { & C:\\nx\\liste.ps1; 'TAMAM' }") || return 1
  printf '%s\n' "$satir" | grep -qx TAMAM || return 1
  mkdir -p "$UYG"
  while read -r p id ad yol hedef yer; do
    [ "$p" = P ] && [[ $id =~ ^[0-9a-f]{32}$ && $ad =~ ^[A-Za-z0-9+/=]+$ && $yol =~ ^[A-Za-z0-9+/=]+$ && $hedef =~ ^[A-Za-z0-9+/=]+$ ]] || continue
    var="$var$id "; grep -qsx "$id" "$DURUM/gizli" && continue
    A=$(grep -lsx "$id" "$UYG"/*.app/Contents/Resources/nx-id | head -1); A="${A%/Contents/Resources/nx-id}"
    if [ -n "$A" ]; then [ "$(cat "$A/Contents/Resources/nx-surum" 2>/dev/null)" = "$YUZ" ] && continue; rm -rf "$A"; fi
    ad=$(printf %s "$ad" | base64 -D | tr -d '\000-\037' | tr '/:' '--' | sed 's/^\.*//' | cut -c1-80); [ -n "$ad" ] || continue
    if [ -z "$A" ] && [ "$SIL" = 1 ] && grep -qsx "$id" "$DURUM/gorulen"; then silinen "$id" "$ad" "$yol" "$yer" && continue; fi
    A="$UYG/$ad.app"; [ -e "$A" ] && A="$UYG/$ad (${id:0:4}).app"
    g=$(mktemp -d); mkdir -p "$g/a.app/Contents/MacOS" "$g/a.app/Contents/Resources" "$g/i.iconset"
    echo "$id" > "$g/a.app/Contents/Resources/nx-id"; echo "$yol" > "$g/a.app/Contents/Resources/yol"
    echo "$hedef" > "$g/a.app/Contents/Resources/hedef"; echo "$YUZ" > "$g/a.app/Contents/Resources/nx-surum"; cp "$R/Yuz" "$g/a.app/Contents/MacOS/Yuz"
    P="$g/a.app/Contents/Info.plist"; /usr/bin/plutil -create xml1 "$P"
    for kv in "CFBundleIdentifier=io.github.ygtars.exedock.$id" "CFBundleName=$ad" "CFBundleExecutable=Yuz" "CFBundlePackageType=APPL" "CFBundleIconFile=simge"; do /usr/bin/plutil -insert "${kv%%=*}" -string "${kv#*=}" "$P"; done
    /usr/bin/plutil -insert NSHighResolutionCapable -bool true "$P"
    if kopya "test@$IP:C:/nx/simge/$id.png" "$g/s.png" 2>/dev/null; then
      for n in 16 32 128 256; do /usr/bin/sips -z $n $n "$g/s.png" --out "$g/i.iconset/icon_${n}x$n.png" >/dev/null 2>&1; done
      /usr/bin/iconutil -c icns -o "$g/a.app/Contents/Resources/simge.icns" "$g/i.iconset" 2>/dev/null
    fi
    /usr/bin/codesign --force -s - "$g/a.app" 2>/dev/null; mv "$g/a.app" "$A"; rm -rf "$g"
    bildir "$(m "$ad was added to your Mac apps." "$ad Mac uygulamalarına eklendi.")"
    echo "+ $ad"
  done <<< "$satir"
  for A in "$UYG"/*.app; do [ -f "$A/Contents/Resources/nx-id" ] || continue; id=$(cat "$A/Contents/Resources/nx-id"); [[ $var == *" $id "* ]] || { echo "- $(basename "$A" .app)"; rm -rf "$A" "$DURUM/kaldiriliyor-$id"; }; done
  for A in "$DURUM"/kaldiriliyor-*; do [ -f "$A" ] && [[ $var != *" ${A##*-} "* ]] && rm -f "$A"; done
  # Görülenler: şu an Mac'te olanlar + silinmiş ama sonucu belli olmayanlar
  { cat "$UYG"/*.app/Contents/Resources/nx-id 2>/dev/null; for id in $(cat "$DURUM/gorulen" 2>/dev/null); do [[ $var == *" $id "* ]] && echo "$id"; done; } | sort -u > "$DURUM/gorulen.$$"; mv "$DURUM/gorulen.$$" "$DURUM/gorulen"
}
izle_baslat() { /usr/bin/pgrep -f "exedock.sh izle" >/dev/null && return; ( trap '' HUP; exec "$R/exedock.sh" izle ) >/dev/null 2>&1 </dev/null & }
case "$1" in
dosya) shift; bilgi_ac; baglan; trap 'bilgi B' EXIT; K=$(date +%Y%m%d-%H%M%S)-$$; w "New-Item 'C:/Gelen/$K' -ItemType Directory | Out-Null"; C=
  for f in "$@"; do n=$(basename "$f"); kopyala "$f" "test@$IP:C:/Gelen/$K/"; r=$?
    [ $r = 3 ] && { w "Remove-Item 'C:/Gelen/$K' -Recurse -Force -EA 0"; exit 0; }; [ $r = 0 ] || hata "$(m "$n could not be sent." "$n gönderilemedi.")"
    case "$(printf %s "$n" | tr A-Z a-z)" in *.exe|*.msi) bilgi "A $(m "Opening “$n”…" "“$n” açılıyor…")"; calistir "$(printf 'C:\\Gelen\\%s\\%s' "$K" "$n" | base64 | tr -d '\n')"; C=1; kill -0 "$BILGI" 2>/dev/null || BILGI=;; esac; done
  [ -n "$C" ] && trap - EXIT; izle_baslat ;;
baglan) baglan; izle_baslat ;;
masaustu) # FreeRDP penceresi; parola Anahtar Zinciri'nden stdin ile gider
  hazirla; F=$(ls /opt/homebrew/opt/freerdp/bin/sdl-freerdp /usr/local/opt/freerdp/bin/sdl-freerdp 2>/dev/null | head -1); [ -n "$F" ] || hata "$(m "FreeRDP was not found: brew install freerdp" "FreeRDP bulunamadı: brew install freerdp")"
  c=$(w '& C:\nx\kimlik.ps1' | tr -dc '0-9a-f'); [ ${#c} = 64 ] || hata "$(m "The identity of Windows could not be verified." "Windows'un kimliği doğrulanamadı.")"
  ( trap '' HUP; { printf '%s\n' /v:127.0.0.1:$PORT "/u:test" "/d:$COMPUTER" "/cert:deny,fingerprint:sha256:$(printf %s "$c" | sed 's/../&:/g; s/:$//')" /size:1600x1000 +dynamic-resolution +clipboard "/kbd:layout:0x$KEYBOARD" "/t:Windows"; printf '/p:'; /usr/bin/security find-generic-password -a test -s "exedock-$VM" -w; } | WLOG_LEVEL=ERROR "$F" /args-from:stdin >"$HOME/Library/Logs/ExeDock-desktop.log" 2>&1 ) >/dev/null 2>&1 & ;;
yer|yersil) # gereksiz dosyaların boyutu (MB) / hepsini sil
  /usr/bin/pgrep -xU "$UID" Yuz >/dev/null && hata "$(m "Close the open Windows programs first." "Önce açık Windows programlarını kapat.")"
  hazirla; c=$(w "& C:\\nx\\temizle.ps1 $([ "$1" = yersil ] && echo -Sil)")
  case "$c" in *KURULUM*) hata "$(m "An installation is still running in Windows. Try again when it is finished." "Windows'ta süren bir kurulum var. Bitince yeniden dene.")";; esac
  c=$(printf '%s\n' "$c" | sed -n 's/^BOYUT \([0-9]*\)$/\1/p'); [ -n "$c" ] || hata "$(m "Windows did not answer." "Windows yanıt vermedi.")"; echo $((c / 1000000)) ;;
goster) mkdir -p "$UYG"; rm -f "$DURUM/gizli"; /usr/bin/open "$UYG" ;;
esitle) hazirla; rm -f "$DURUM/gizli"; esitle ;;
izle) SIL=1; i=0; while :; do i=$((i+1)); [ $i -le 180 ] && sleep 8 || sleep 30; s '[ "$(LC_ALL=C virsh -c qemu:///system domstate '"$VM"' | head -1)" = running ]' || exit 0; esitle; done ;;
kapat|temiz)
  s 'virsh -c qemu:///system shutdown '"$VM"' >/dev/null 2>&1; for i in $(seq 1 40); do [ "$(LC_ALL=C virsh -c qemu:///system domstate '"$VM"' | head -1)" = "shut off" ] && exit 0; sleep 2; done; exit 1' || hata "$(m "Windows did not shut down." "Windows kapanmadı.")"
  tunel_kapat
  if [ "$1" = temiz ]; then s 'virsh -c qemu:///system snapshot-revert '"$VM $SNAPSHOT"'' || hata "$(m "Could not go back to the clean state." "Temiz hale dönülemedi.")"
    for A in "$UYG"/*.app; do [ -f "$A/Contents/Resources/nx-id" ] && rm -rf "$A"; done; rm -f "$DURUM"/gorulen "$DURUM"/gizli "$DURUM"/kaldiriliyor-*; fi ;;
*) hata "$(m "Unknown command: $1" "Bilinmeyen komut: $1")" ;;
esac
exit 0
