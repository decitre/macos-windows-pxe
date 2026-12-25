#!/bin/bash
# Stage a new service directory. Never touch disks or network settings.
set -euo pipefail
cd "$(dirname "$0")/.."
iso=${1:?Usage: scripts/setup.sh /Volumes/MOUNTED_ISO en8}
nic=${2:?Specify the dedicated Ethernet interface}
[[ $nic =~ ^en[0-9]+$ ]] || { echo "Expected en followed by digits" >&2; exit 1; }
[[ ! -e runtime && ! -L runtime ]] || { echo "Move runtime aside first" >&2; exit 1; }
for f in efi/microsoft/boot/bcd boot/boot.sdi sources/boot.wim sources/install.wim; do
  [[ -s "$iso/$f" ]] || { echo "Missing $iso/$f" >&2; exit 1; }
done
tmp=$(mktemp -d .stage.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
root="$tmp/runtime/tftp"
mkdir -p "$root/Boot" "$root/sources"
fetch() {
  local name=$1 url=$2 hash=$3
  if [[ -n ${PXE_CACHE:-} ]]; then
    cp "$PXE_CACHE/$name" "$tmp/$name"
  else
    curl -fsSL --proto '=https' "$url" -o "$tmp/$name"
  fi
  echo "$hash  $tmp/$name" | shasum -a 256 -c -
}
fetch ipxeboot.tar.gz https://github.com/ipxe/ipxe/releases/download/v2.0.0/ipxeboot.tar.gz \
  01a526d4cc791fc30362259c609d6c506cc64a7bdff51b9a5eb788354e17eee1
fetch wimboot https://github.com/ipxe/wimboot/releases/download/v2.9.0/wimboot \
  5f067ccdc4d084d5bf77b6c853bd0f8402dfc2b4cd1b103d358993ae97fae8e3
tar -xzf "$tmp/ipxeboot.tar.gz" -C "$tmp" ipxeboot/x86_64-sb
cp -L "$tmp/ipxeboot/x86_64-sb/"*.efi "$root/"
cp "$tmp/wimboot" config/boot.ipxe "$root/"
cp "$iso/efi/microsoft/boot/bcd" "$root/Boot/BCD"
cp "$iso/boot/boot.sdi" "$root/Boot/boot.sdi"
cp "$iso/sources/boot.wim" "$root/sources/boot.wim"
sed "s/^interface=en8$/interface=$nic/" config/dnsmasq.conf > "$tmp/runtime/dnsmasq.conf"
dnsmasq --test --conf-file="$tmp/runtime/dnsmasq.conf"
mv "$tmp/runtime" runtime
echo "Prepared runtime for $nic. No services started."
