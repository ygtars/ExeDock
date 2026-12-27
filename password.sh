#!/bin/bash
# password.sh new   : random password -> macOS Keychain
# password.sh uygula: applies the Keychain password to Windows (e.g. after going back to the snapshot)
# The password is never printed or put on a command line.
set -e -o pipefail; . "${EXEDOCK_CONFIG:-$HOME/.config/exedock/config}"; O=(-o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new)
read_pw() { /usr/bin/security find-generic-password -a test -s "exedock-$VM" -w; }
case "$1" in
new) printf 'add-generic-password -U -a test -s "exedock-%s" -l "ExeDock" -w "Nx1-%s"\n' "$VM" "$(openssl rand -hex 16)" | /usr/bin/security -i ;;
uygula)
  e=$(printf '%s' '$ProgressPreference="SilentlyContinue"; $p=ConvertTo-SecureString ([Console]::In.ReadLine().Trim()) -AsPlainText -Force; foreach($u in "test","Administrator"){ Set-LocalUser $u -Password $p -ErrorAction Stop; Set-LocalUser $u -PasswordNeverExpires $true }; "UYGULANDI"' | iconv -t UTF-16LE | base64 | tr -d '\n')
  read_pw | /usr/bin/ssh "${O[@]}" -J "$HOST" "test@$IP" "powershell -NoProfile -EncodedCommand $e" | grep UYGULANDI >/dev/null ;;
esac
