# macos-windows-pxe

Install Windows 11 on an x64 UEFI PC using a Mac, a direct Ethernet cable and a USB stick. No Windows host is required.

This worked on an HP EliteBook 840 G5 that returned to the boot menu when USB boot was selected. The PC could still boot over IPv4 and read the USB stick once Windows PE was running. That distinction made the reinstall possible.

```text
Mac (Apple silicon)                   PC (x64 UEFI)
dnsmasq / DHCP + TFTP  ── Ethernet ─▶ signed iPXE shim → iPXE
Python / HTTP          ── Ethernet ─▶ boot.ipxe → wimboot → Windows PE
USB stick              ── local ────▶ install*.swm → DISM → internal SSD
                                                     BCDBoot → Windows
```

**Scope.** The original installation reached Windows 11 Pro first-run setup on the internal SSD. The scripts here reproduce the recovered files. They have been tested through file comparison and configuration validation. A second hardware installation with these wrappers is still untested. See [field notes and troubleshooting](docs/field-notes.md).

## Before you start

- Use a PC you are authorized to erase. Back up files and recovery keys elsewhere. A clean install destroys existing partitions and does not clear a firmware password or release an organization-managed device.
- Check [Windows 11 requirements](https://www.microsoft.com/windows/windows-11-specifications), licensing, UEFI IPv4 network boot and wired Ethernet. Firmware must trust the signed boot chain. No firmware changes were needed in this case.
- Use a **direct cable** between the PC and a dedicated Mac Ethernet adapter. DHCP on a shared LAN could disrupt other devices. TFTP and HTTP are unauthenticated. Keep this link isolated throughout.
- Get a blank 16 GB or larger USB stick, [Homebrew](https://brew.sh/) and a [Microsoft Windows 11 x64 ISO](https://www.microsoft.com/software-download/windows11). Verify the download against Microsoft's SHA-256 for that release and language. The target CPU determines the ISO architecture, even on an M-series Mac.

## 1. Prepare the Windows image on USB

Mount the ISO by double-clicking it. Replace the example volume name with yours. Run commands from the repository root in Terminal.

```sh
git clone https://github.com/decitre/macos-windows-pxe.git
cd macos-windows-pxe
brew install dnsmasq wimlib python
ls /Volumes
ISO=/Volumes/CCCOMA_X64FRE_EN-GB_DV9
wimlib-imagex info "$ISO/sources/install.wim"
```

This recipe expects `sources/install.wim`. For ESD-only media, obtain a WIM-based ISO before proceeding. Record the index for the edition you own. Index 6 was Pro on our media.

**Formatting erases the USB device.** In Disk Utility choose View → Show All Devices. Verify the removable stick by model and capacity, then erase it as MS-DOS (FAT), Master Boot Record, named `WINFILES`. Confirm FAT32 and the mount point with `diskutil info /Volumes/WINFILES`. Skip formatting and splitting if you already have matching split installation media.

```sh
USB=/Volumes/WINFILES
diskutil info "$USB"
```

After confirming the volume, split the image into pieces below FAT32's 4 GiB file limit. Only the image parts are needed on this stick for manual deployment. Keep them together.

```sh
mkdir "$USB/sources" &&
  wimlib-imagex split "$ISO/sources/install.wim" "$USB/sources/install.swm" 3800 &&
  wimlib-imagex verify "$USB/sources/install.swm" --ref="$USB/sources/install*.swm" &&
  diskutil eject "$USB"
```

Wait for successful verification and ejection. Keep the ISO mounted on the Mac. Plug the stick into the PC.

## 2. Configure the isolated link

```sh
networksetup -listallhardwareports
```

Identify the Ethernet adapter by hardware port. `en8` was ours. Record its original TCP/IP settings. In System Settings → Network → that adapter → Details → TCP/IP, set IPv4 manually to `192.168.50.1` with mask `255.255.255.0` and no router. Leave Internet Sharing off. If another active network uses this subnet, disconnect it before serving. Keep internet access for the downloads in step 3.

```sh
ipconfig getifaddr en8
```

Expect `192.168.50.1`. Substitute your interface in both commands below and above.

## 3. Stage the boot files

```sh
./scripts/setup.sh "$ISO" en8
```

The script downloads pinned iPXE and wimboot releases, checks SHA-256, copies files from the mounted ISO and checks dnsmasq syntax. For offline use set `PXE_CACHE` to a directory containing the same `ipxeboot.tar.gz` and `wimboot`. Move any existing `runtime/` aside before staging again. The script never formats media or starts services.

```text
runtime/
  dnsmasq.conf
  tftp/
    ipxe-shim.efi  ipxe.efi  shimx64.efi  snponly-shim.efi  snponly.efi
    boot.ipxe      wimboot
    Boot/BCD                   ← ISO efi/microsoft/boot/bcd
    Boot/boot.sdi              ← ISO boot/boot.sdi
    sources/boot.wim           ← ISO sources/boot.wim
```

## 4. Start two foreground servers

In Terminal A, from the repository root, run

```sh
./scripts/serve.sh http
```

In Terminal B, from the same directory, check HTTP and start DHCP/TFTP only after verifying the physical cable goes directly to the PC.

```sh
curl -fsS http://192.168.50.1:8080/boot.ipxe &&
  ./scripts/serve.sh dhcp
```

Type your interface name when asked. Only dnsmasq runs under sudo. Leave both terminals open. The scripts supply the TFTP root at launch. Starting the recovered config alone omits that detail.

## 5. Boot the PC and install

On the EliteBook, power on, tap Esc, press F9 and choose **IPv4 Network Boot**. Watch for a DHCP lease, TFTP requests for `ipxe-shim.efi` and `ipxe.efi`, then HTTP requests for `boot.ipxe`, `wimboot`, `Boot/BCD`, `Boot/boot.sdi` and `sources/boot.wim`. Wait for Windows Setup.

**Continue with [Windows PE → internal SSD](docs/windows-installation.md)** for drive identification, partitioning, image deployment and UEFI startup.

## 6. Shut down and restore the Mac

Once the PC boots from the SSD, press Ctrl-C in each server terminal. Disconnect the cable before reconnecting the adapter to any LAN. Restore the adapter's original IPv4 settings, eject the ISO and remove the generated `runtime/` directory when finished. No background service or startup item is installed by these scripts.

## References

- [iPXE Secure Boot](https://ipxe.org/secboot) and [network booting Windows PE](https://ipxe.org/howto/winpe)
- [Microsoft split image deployment](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/split-a-windows-image--wim--file-to-span-across-multiple-dvds?view=windows-11)
- [wimlib split](https://wimlib.net/man1/wimsplit.html) and [dnsmasq manual](https://thekelleys.org.uk/dnsmasq/docs/dnsmasq-man.html)

Windows media and third-party binaries are obtained separately and remain subject to their own licenses.
