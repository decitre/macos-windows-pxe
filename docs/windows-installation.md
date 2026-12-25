# Windows PE → internal SSD

Start at [Mac setup and network boot](../README.md). At the Windows Setup screen, press Shift+F10 (on some laptops Fn+Shift+F10). Windows PE runs from RAM, normally `X:`. The network download provided the installer environment. The full operating system is on USB.

## 1. Identify the source before touching the destination

```bat
diskpart
list disk
list volume
exit
```

Identify the USB volume by label and size. Substitute its actual letter for `D:` throughout. A pre-existing installation stick may have a different label. If needed, use `wpeutil SetKeyboardLayout 0407:00000407` for a German keyboard. Check Y/Z, colon and backslash before entering commands.

```bat
dir D:\sources\install*.swm
dism /Get-WimInfo /WimFile:D:\sources\install.swm
dism /Get-WimInfo /WimFile:D:\sources\install.swm /Index:6
```

Confirm all parts are present and the edition, language and architecture are correct. Substitute your licensed edition's index for 6. The tested ISO showed Windows 11 Pro x64, en-GB. Stop if anything is missing. A readable first part alone cannot prove the other parts are intact.

## 2. Verify the destination

Disconnect unrelated storage. Leave the source USB plugged in. The original target was a 256 GB Samsung NVMe SSD, roughly 238 GiB. Never assume a disk number. Replace `N` with the verified internal disk number.

```bat
diskpart
list disk
select disk N
detail disk
list partition
list volume
```

**Stop here.** Check the selected model, capacity, existing partitions and backups. If the SSD is missing, see [troubleshooting](field-notes.md). Confirm S, W and R are unused or substitute free letters consistently. Stay in this same DiskPart session.

## 3. Clean install only

**The next command removes the partition table on the selected disk, including recovery and data partitions.** Proceed only if you intend to erase that entire disk. This is a reproducible example for a modern UEFI PC with a large enough SSD. The exact partition sizes from the original install were not preserved. Run one command at a time and stop on any error.

```text
clean
convert gpt
create partition efi size=260
format quick fs=fat32 label="System"
assign letter=S
create partition msr size=16
create partition primary
shrink minimum=2048
format quick fs=ntfs label="Windows"
assign letter=W
create partition primary
format quick fs=ntfs label="Recovery"
assign letter=R
set id="de94bba4-06d1-4d40-a16a-bfd50179d6ac"
gpt attributes=0x8000000000000001
list partition
list volume
exit
```

Check S is the FAT32 EFI partition, W the large Windows partition and R the recovery partition. These are temporary letters in Windows PE.

## 4. Apply the image

```bat
dism /Apply-Image /ImageFile:D:\sources\install.swm /SWMFile:D:\sources\install*.swm /Index:6 /ApplyDir:W:\
```

Wait for 100% and a success message. Check `dir W:\Windows`. If deployment fails, check the USB and index before doing anything else. Repeating `clean` is unnecessary.

## 5. Prepare recovery and UEFI startup

For the example recovery layout, register Windows RE using the deployed image. This is an additional recommendation. If the recovery image is absent, skip these three commands and check recovery after first boot.

```bat
mkdir R:\Recovery\WindowsRE
copy /y W:\Windows\System32\Recovery\Winre.wim R:\Recovery\WindowsRE\
W:\Windows\System32\Reagentc.exe /Setreimage /Path R:\Recovery\WindowsRE /Target W:\Windows
```

Create the boot files on the verified EFI partition and inspect the result.

```bat
bcdboot W:\Windows /s S: /f UEFI
dir S:\EFI\Microsoft\Boot\bootmgfw.efi
```

The original procedure also ran the following command. The explicit `/s` form skips UEFI NVRAM registration. The second call lets BCDBoot choose the system partition and create a firmware entry. Use it only with the intended SSD as the sole eligible system disk. After DISM finishes, change back to X: and remove the USB stick before this step. If several internal EFI partitions exist, resolve the ambiguity before continuing.

```bat
cd /d X:\
bcdboot W:\Windows
```

Wait for successful boot-file creation. Disconnect Ethernet, then run `wpeutil reboot`. Choose **Windows Boot Manager** via F9 if necessary. Reaching region and keyboard selection confirms the internal boot worked.

## 6. After first boot

Complete setup with the appropriate language and keyboard, reconnect to a normal network, run Windows Update and check Device Manager, activation and `reagentc /info` from an elevated terminal. If recovery is disabled, verify the recovery path before running `reagentc /enable`. Activation and recovery status were not established by the original boot test. [Stop the Mac servers and restore networking](../README.md#6-shut-down-and-restore-the-mac).

Microsoft references: [UEFI/GPT partition layout](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/configure-uefigpt-based-hard-drive-partitions?view=windows-11), [apply Windows and recovery images](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/capture-and-apply-windows-system-and-recovery-partitions?view=windows-11), [BCDBoot options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/bcdboot-command-line-options-techref-di?view=windows-11).
