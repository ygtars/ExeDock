#!/bin/bash
# Runs on the KVM server; setup.sh calls it.
#   install.sh check|finish <vm> <ip>
#   install.sh create <vm> <ip> <keyboard> <locale> <timezone>
set -e -o pipefail; cd "$(dirname "$0")"; umask 077; export LC_ALL=C
VM="$2"; IP="$3"; I=/var/lib/libvirt/images; V="sudo virsh -c qemu:///system"
die() { echo "error: $1" >&2; exit 1; }
[[ $VM =~ ^[A-Za-z0-9_-]+$ ]] || die "bad VM name"
case "$1" in
check)
  [ "$(uname -m)" = x86_64 ] && [ -e /dev/kvm ] || die "this server has no usable KVM (x86_64 with virtualization on)"
  command -v apt-get >/dev/null || die "only Ubuntu and Debian are supported"
  sudo apt-get update -qq; sudo apt-get install -y -qq qemu-system-x86 libvirt-daemon-system virtinst genisoimage curl netcat-openbsd
  sudo usermod -aG libvirt "$USER"
  if $V dominfo "$VM" >/dev/null 2>&1; then die "a VM named $VM already exists"; fi
  [ "$(df --output=avail -BG $I | tail -1 | tr -dc 0-9)" -ge "${MIN_GB:-40}" ] || die "at least ${MIN_GB:-40} GB of free space is needed in $I"
  [[ $($V net-info default) =~ Active:\ *yes ]] || $V net-start default; $V net-autostart default
  if [[ $($V net-dumpxml default) == *"ip='$IP'"* ]]; then die "$IP is already reserved in the libvirt network"; fi ;;
create)
  undo() { # on failure leave nothing behind, so setup.sh can simply be run again
    rm -f password iso/autounattend.xml unattend.iso # these hold the password
    [ -n "$DONE" ] && return
    [ -n "$MAC" ] && $V net-update default delete ip-dhcp-host "<host mac='$MAC' name='$VM' ip='$IP'/>" --live --config
    sudo rm -f -- "${I:?}/${VM:?}-windows.iso" "${I:?}/${VM:?}-virtio.iso" "${I:?}/${VM:?}-unattend.iso"
    rm -f windows.iso virtio.iso iso/setup.ps1 iso/key.pub autounattend.xml setup.ps1 key.pub install.sh; rmdir iso; rmdir "$PWD"
  }
  trap undo EXIT
  MAC=$(printf '52:54:00:%02x:%02x:%02x' $((RANDOM % 256)) $((RANDOM % 256)) $((RANDOM % 256)))
  $V net-update default add ip-dhcp-host "<host mac='$MAC' name='$VM' ip='$IP'/>" --live --config
  curl -fsSL --retry 3 -o virtio.iso https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win.iso
  mkdir iso; sed -e "s/@PW@/$(cat password)/g" -e "s/@KB@/$4/g" -e "s/@LOC@/$5/g" autounattend.xml > iso/autounattend.xml
  sed -e "s/@TZ@/$6/" setup.ps1 > iso/setup.ps1; cp key.pub iso/
  genisoimage -quiet -J -r -V UNATTEND -o unattend.iso iso
  for f in windows virtio unattend; do sudo mv "$f.iso" "$I/$VM-$f.iso"; sudo chown root:root "$I/$VM-$f.iso"; done
  sudo virt-install --connect qemu:///system --name "$VM" --memory 4096 --vcpus 4 --cpu host-passthrough --machine q35 --osinfo detect=on,require=off --import \
    --features hyperv.relaxed.state=on,hyperv.vapic.state=on,hyperv.spinlocks.state=on,hyperv.spinlocks.retries=8191 --clock offset=localtime,hypervclock_present=yes \
    --disk "path=$I/$VM.qcow2,size=${DISK_GB:-32},format=qcow2,bus=virtio,discard=unmap,boot.order=1" \
    --disk "path=$I/$VM-windows.iso,device=cdrom,bus=sata,readonly=on,boot.order=2" --disk "path=$I/$VM-virtio.iso,device=cdrom,bus=sata,readonly=on" --disk "path=$I/$VM-unattend.iso,device=cdrom,bus=sata,readonly=on" \
    --network "network=default,model=virtio,mac=$MAC" --graphics vnc,listen=127.0.0.1 --video vga --channel unix,target.type=virtio,target.name=org.qemu.guest_agent.0 --noautoconsole; DONE=1 ;;
finish)
  $V shutdown "$VM"; for i in $(seq 1 90); do [ "$($V domstate "$VM" | head -1)" = "shut off" ] && break; sleep 2; done
  [ "$($V domstate "$VM" | head -1)" = "shut off" ] || die "Windows did not shut down"
  for t in $($V domblklist "$VM" --details | awk '$2 == "cdrom" && $4 != "-" {print $3}'); do $V change-media "$VM" "$t" --eject --config; done
  # the unattend ISO holds the password
  sudo rm -f -- "${I:?}/${VM:?}-windows.iso" "${I:?}/${VM:?}-virtio.iso" "${I:?}/${VM:?}-unattend.iso"
  $V snapshot-create-as "$VM" clean; $V start "$VM"
  rm -f iso/setup.ps1 iso/key.pub autounattend.xml setup.ps1 key.pub install.sh; rmdir iso; rmdir "$PWD" ;;
*) die "usage: install.sh check|create|finish" ;;
esac
