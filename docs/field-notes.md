# What worked on the EliteBook

| Component | Observed setup |
| --- | --- |
| Host | Apple M3 Mac, arm64, macOS 26.6.2 at recovery |
| Tools | dnsmasq 2.93, wimlib 1.14.5, [iPXE 2.0.0](https://github.com/ipxe/ipxe/releases/tag/v2.0.0) x86_64-sb, [wimboot 2.9.0](https://github.com/ipxe/wimboot/releases/tag/v2.9.0) |
| Target | HP EliteBook 840 G5, Core i5-8350U, Samsung 256 GB NVMe |
| Media | Windows 11 Pro x64, English UK, index 6, mounted image build 26300.9457 |
| Result | Windows first-run setup from the internal SSD |

## How we got there

1. The firmware offered USB boot but returned to the boot menu. The same symptom occurred with the SSD disconnected. The exact firmware restriction was never established. Removing the SSD or erasing it on the Mac is unnecessary for this procedure.
2. IPv4 network boot was available. Earlier DHCP configurations pointed to `bootx64.efi`, `wdsmgfw.efi` and unsigned `ipxe.efi`. None was the final working configuration.
3. The working [dnsmasq config](../config/dnsmasq.conf) handed firmware the signed shim and gave clients identifying as iPXE the HTTP script. This avoids handing iPXE its own loader repeatedly. DNS is disabled and the DHCP replies omit gateway and DNS options.
4. The signed x64 EFI files were placed together at the TFTP root. The [HTTP script](../config/boot.ipxe) fetched wimboot and three Windows files. The BCD under `Boot/BCD` matched the UEFI store on the ISO. An earlier backup matched the BIOS store. The successful run used the UEFI copy.
5. The graphical installer asked for a driver. Windows PE could read the USB image and see the SSD, so we switched to DISM and BCDBoot. This avoided diagnosing that prompt by guesswork. Windows then booted from the SSD without changing the BIOS configuration.

## Troubleshooting by last successful step

| Symptom | Check next |
| --- | --- |
| No DHCP lease | Confirm cable link, adapter name, static address and IPv4 network boot. Check for Internet Sharing or another DHCP service. Never test on a shared LAN. |
| Lease but no EFI download | Check the TFTP root, filename case, directory permissions and firewall prompts. Keep the service directory on a local disk. |
| Shim loads but iPXE fails | Verify `ipxe.efi` is beside `ipxe-shim.efi` and both come from the same signed x64 bundle. Firmware trust and revocation lists vary. Consult your administrator if the firmware rejects the release. |
| Repeating EFI download | Inspect the DHCP user class and the two tagged boot rules. The second request should get the HTTP URL. |
| Missing `autoexec.ipxe` | Harmless in this run because the DHCP-provided `boot.ipxe` loaded next. Check HTTP logs. |
| HTTP 404 or stalled boot | Check exact file case, address, port and that the server root is `runtime/tftp`. Wait for the large WIM transfer. |
| Windows Setup asks for drivers | Use Shift+F10 and inspect disks and volumes. If the SSD is absent, obtain the appropriate OEM storage driver and load its INF with `drvload`. If only the USB is absent, reconnect it and recheck letters. |
| DISM cannot find a file | Check every SWM part is together, recheck the letter and quote paths containing spaces. Change to `X:\` before unplugging USB. |
| Firmware returns to its menu | Confirm the EFI file exists and Windows Boot Manager is registered. See [BCDBoot steps](windows-installation.md#5-prepare-recovery-and-uefi-startup). Do not repartition to repair a boot entry. |

## Reproduction checks

With the original ISO mounted, the setup script produced a byte-for-byte match for the final dnsmasq config, boot script, five EFI files, wimboot, BCD, boot.sdi and boot.wim. The signed archive came from the pinned release. The cached wimboot matched its upstream release digest. Extra files from earlier attempts were omitted. The minimal directory still needs an independent hardware boot test.

To compare another recovered directory locally, replace the path below and run from the project root after staging with the same interface and media.

```sh
original="$HOME/pxe"
cmp config/dnsmasq.conf "$original/dnsmasq.conf" &&
  (cd runtime && for f in tftp/*.efi tftp/boot.ipxe tftp/wimboot tftp/Boot/* tftp/sources/boot.wim
   do
     cmp "$f" "$original/$f" || exit 1
   done)
```

When reporting problems, include the last successful step, hardware model, tool versions and sanitized error text. Remove device identifiers, network addresses unique to your site, account information and keys. Do not upload installation media or firmware dumps.
