#!/bin/bash
# setup.sh user@server /path/to/windows-server-2019-eval.iso
# Creates the Windows VM on an Ubuntu/Debian KVM server, then builds and installs ExeDock.app.
set -e -o pipefail; cd "$(dirname "$0")"
die() { echo "error: $1" >&2; exit 1; }
HOST="$1"; ISO="$2"; VM="${VM:-exedock}"; DISK_GB="${DISK_GB:-32}"; IP="${IP:-192.168.122.139}"; CONF="${EXEDOCK_CONFIG:-$HOME/.config/exedock/config}"; unset EXEDOCK_CONFIG
[ -n "$HOST" ] && [ -f "$ISO" ] || die "usage: ./setup.sh user@server /path/to/windows-server-2019-eval.iso"
[[ $VM =~ ^[A-Za-z0-9_-]+$ && $IP =~ ^192\.168\.122\.[0-9]+$ ]] || die "VM must be a simple name and IP must be in 192.168.122.0/24"
[[ $DISK_GB =~ ^[0-9]+$ && ${MIN_GB:-40} =~ ^[0-9]+$ ]] || die "DISK_GB and MIN_GB must be numbers"
[ -e "$CONF" ] && die "$CONF already exists. Move it away to set up again."
command -v brew >/dev/null || die "Homebrew is needed: https://brew.sh"
command -v clang >/dev/null && command -v swift >/dev/null || die "run this first: xcode-select --install"
brew list freerdp >/dev/null 2>&1 || brew install freerdp
KEY="${KEY:-$HOME/.ssh/id_ed25519.pub}"; [ -f "$KEY" ] || die "no SSH key at $KEY (create one with ssh-keygen, or set KEY=...)"
O=(-o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new)
ssh -n "${O[@]}" "$HOST" true || die "cannot log in to $HOST with an SSH key"
if [[ $(defaults read -g AppleLocale) == tr* ]]; then L=(041f:0000041f tr-TR "Turkey Standard Time"); KB=41F; else L=(0409:00000409 en-US UTC); KB=409; fi

echo "This installs KVM on $HOST and creates the VM \"$VM\" (4 vCPU, 4 GB RAM, up to $DISK_GB GB disk)."
echo "Windows is installed unattended, which accepts the Microsoft evaluation license for you."
read -r -p "Continue? [y/N] " a; [[ $a == [yY]* ]] || exit 1

mkdir -p "$(dirname "$CONF")"; T="$CONF.new"
printf 'HOST=%q\nVM=%q\nIP=%q\nCOMPUTER=EXEDOCK\nSNAPSHOT=clean\nKEYBOARD=%q\n' "$HOST" "$VM" "$IP" "$KB" > "$T"
EXEDOCK_CONFIG="$T" ./password.sh new
D=$(ssh -n "${O[@]}" "$HOST" 'umask 077; mktemp -d ~/exedock-setup.XXXXXX')
scp -q "${O[@]}" server/* "$HOST:$D/"; scp -q "${O[@]}" "$KEY" "$HOST:$D/key.pub"
ssh -t -o ConnectTimeout=8 "$HOST" "MIN_GB=${MIN_GB:-40} bash '$D/install.sh' check '$VM' '$IP'" || { ssh -n "${O[@]}" "$HOST" "cd '$D' && rm -f install.sh setup.ps1 autounattend.xml key.pub && rmdir '$D'"; exit 1; }
echo "Copying the Windows ISO…"; scp "${O[@]}" "$ISO" "$HOST:$D/windows.iso"
security find-generic-password -a test -s "exedock-$VM" -w | ssh "${O[@]}" "$HOST" "umask 077; cat > '$D/password'"
ssh -t -o ConnectTimeout=8 "$HOST" "DISK_GB=$DISK_GB bash '$D/install.sh' create '$VM' '$IP' '${L[0]}' '${L[1]}' '${L[2]}'"

echo "Windows is installing. This takes a while…"
for i in $(seq 1 240); do
  ssh -n "${O[@]}" -J "$HOST" "test@$IP" 'if exist C:\setup.done echo READY' 2>/dev/null | grep READY >/dev/null && ok=1 && break; sleep 15
done
[ -n "$ok" ] || die "Windows did not become ready in an hour. Look at the VM on $HOST: virsh -c qemu:///system vncdisplay $VM"
sleep 60 # setup restarts Windows once more
ssh -t -o ConnectTimeout=8 "$HOST" "bash '$D/install.sh' finish '$VM' '$IP'"
mv "$T" "$CONF"; ./build.sh
echo "Done. Double-click an .exe, or open the Windows folder in Applications."
