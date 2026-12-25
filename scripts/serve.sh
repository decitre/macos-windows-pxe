#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
nic=$(sed -n 's/^interface=//p' runtime/dnsmasq.conf)
ip=192.168.50.1
[[ $nic =~ ^en[0-9]+$ && $(ipconfig getifaddr "$nic") == "$ip" ]] || {
  echo "Expected $ip on dedicated Ethernet ($nic). Check Network settings." >&2
  exit 1
}
root="$PWD/runtime/tftp"
for f in ipxe-shim.efi ipxe.efi boot.ipxe wimboot Boot/BCD Boot/boot.sdi sources/boot.wim; do
  [[ -s "$root/$f" ]] || { echo "Missing $f" >&2; exit 1; }
done
case ${1:-} in
  http) exec python3 -m http.server 8080 --bind "$ip" --directory "$root" ;;
  dhcp)
    echo "DHCP on $nic. Only proceed on a direct cable to the target PC."
    read -r -p "Type the isolated interface name to confirm: " answer
    [[ $answer == "$nic" ]] || exit 1
    exec sudo "$(command -v dnsmasq)" --no-daemon \
      --conf-file="$PWD/runtime/dnsmasq.conf" --tftp-root="$root" \
      --dhcp-leasefile="$PWD/runtime/leases" ;;
  *) echo "Usage: scripts/serve.sh http|dhcp" >&2; exit 1 ;;
esac
