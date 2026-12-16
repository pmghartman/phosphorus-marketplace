# Pi 5 workflow (mulab-pi5)

OSMX boots natively on the Pi 5 from the SD card. Debian on the same card is the fallback, the way new builds get installed, and the safety net: every boot of OSMX is a trial that resets into Debian if it is not confirmed.

## How the Pi boots

- The SD's FAT boot partition holds both systems. `config.txt` boots OSMX (`tools/pi5-tryboot.sh native`). `tryboot.txt` boots Debian; `config-debian.txt` is a copy of it.
- OSMX boots through UEFI (`osmx-tryboot/RPI_EFI.fd`, built by `tools/pi5/uefi/build.sh` with the trial-watchdog patches): the kernel is `EFI/BOOT/BOOTAA64.EFI` and the boot archive `osmx/initrd`, both on the boot partition.
- `osmx-tryboot/trial.conf` controls the trial (read by `kernel/arm64/trial.bi`). A native boot has `trial=0` and `confirm=120`: if `bootok` doesn't confirm the boot within 120 s, the kernel resets into Debian. `bootok` confirms once /disk is mounted and the network has an address. Other keys: `watchdog=` (PM block), `timeout=`, `cpus=`, `log=`/`logsize=` (ramoops console zone), `sdrun=` or the partition fence (the only SD sectors OSMX may touch).
- The PM watchdog covers hangs in the UEFI firmware and in OSMX. Any reset during a trial lands in Debian, where `./pi5-tryboot.sh log` prints the last trial's kernel log from ramoops.
- `/disk` is OSMX's own partition (mmcblk0p3, type `da`, made by `tools/pi5-repart.sh`), formatted SqFS and served by `sqfsd`. OSMX can't read or write Debian's partitions or the FAT boot partition.

## Moving between the systems

```bash
O="-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"
```

- OSMX -> Debian: `timeout 8 ssh $O root@10.10.10.1 'vcmbox debian'`. The call times out (rc 124) because the board resets. Debian answers as `ryan@10.10.10.1` about 50 s later (`uname -r` shows `...rpi-2712`).
- Debian -> OSMX: a plain `sudo reboot`. OSMX answers as `root@10.10.10.1` about 55 s later (`uname -a` shows `osmx osmx <OS_VERSION> aarch64`, the release in `abi/sys.bi`).
- OSMX -> OSMX: `vcmbox reboot`.
- Root on OSMX takes mulab-02's key, from `/disk/etc/ssh/authorized_keys`.
- sshd and vncd are svcd services of the boot archive (`tools/pi5/boot/etc/services`, added by `tools/build-arm64.sh`), not started by `/disk/etc/diskcheck.osh`: `svc restart sshd` brings sshd back, and nothing on `/disk` can keep it from starting.

## Building and installing a whole system (kernel, init, svcd, ...)

On mulab-02, in your clone:

```bash
PATH=/path/to/llvm/bin:$PATH BIC=/path/to/bic tools/build-arm64.sh
```

This builds `build/esp-arm64/EFI/BOOT/BOOTAA64.EFI` and the boot archive, then runs `check-arm64-vregs.sh` (it needs `llvm-objdump` on PATH). It takes about a minute. Then bundle it:

```bash
tools/pi5-tryboot.sh bundle UEFI_DIR OUT.tar
```

UEFI_DIR is the output of `tools/pi5/uefi/build.sh`. To keep the firmware the Pi already has, pass a stub directory that holds `RPI_EFI.fd` containing the text `trial boot: PM watchdog armed`, a `bcm2712-rpi-5-b.dtb` and `overlays/bcm2712d0.dtbo`. The install step below then puts back the Pi's own firmware.

Serve the bundle to the Pi from mulab-02, on its mesh or cable address (for example, `python3 -m http.server PORT --bind ADDR` in its directory). Then, in Debian on the Pi:

```bash
D=$(mktemp -d); cd $D
curl -sS -o b.tar http://MULAB02/OUT.tar && tar xf b.tar
rm -rf osmx-tryboot && mkdir -p osmx-tryboot/overlays
cp /boot/firmware/osmx-tryboot/RPI_EFI.fd /boot/firmware/osmx-tryboot/bcm2712*.dtb osmx-tryboot/
cp /boot/firmware/osmx-tryboot/overlays/bcm2712d0.dtbo osmx-tryboot/overlays/
./pi5-tryboot.sh install && sudo reboot
```

`install` keeps the native setup (config.txt for OSMX, trial.conf's confirm=). If the new build doesn't confirm, the Pi comes back in Debian: read `./pi5-tryboot.sh log`, fix, and install again.

## Updating one program without a reboot

A userland program other than init, svcd, sqfsd and tmpfs can be replaced live:

```bash
osupdate install NAME http://MULAB02/NAME.efi [SHA256]   # or a file path
osupdate list
osupdate revert NAME          # the previous copy, then the boot archive's
```

Build the program on its own with `bic build --target uefi --arch arm64 -I . -o NAME.efi user/NAME/main.bi` and serve it the same way. osupdate checks that the file is a PE for this processor, and its SHA256 when one is given. It keeps the copy in `/disk/osmx/bin`, binds it over `/bin/NAME` and restarts the running services whose `exec` is `/bin/NAME`. At boot, `overrides.svc` binds the overrides again. Revert them before installing a whole system that already contains the change, so the newer boot-archive copy isn't hidden.

## Updating the whole system from OSMX (boot slots)

Once `pi5-tryboot.sh install` has run with mmcblk0p3 as /disk, the boot partition holds `osmx/boot.cfg` and two slots (`a.efi`/`a.ird`, `b.efi`/`b.ird`), each in one run of sectors that `trial.conf`'s `slotrun=` lines give OSMX. From OSMX:

```
osupdate system http://MULAB02:18096/esp-arm64   # URL/EFI/BOOT/BOOTAA64.EFI and URL/osmx/initrd
osupdate slots                                   # what each slot holds; boot/try/tried/failed
osupdate boot a|b|none                           # which slot later boots start (none: stage 0)
```

`system` writes the build into the slot not running, reads it back, sets `try=` and reboots. Stage 0 (the kernel `install` put at `EFI/BOOT/BOOTAA64.EFI`) turns `try=X` into `tried=X` and starts `osmx/X.efi` through the firmware's LoadImage. If bootok confirms that boot, it promotes the slot (`boot=X`). A trial that does not confirm resets back into stage 0 (the kernel keeps the tryboot flag off for slot trials). Stage 0 then records `failed=X` and starts the previous `boot=`. Debian (tryboot) remains the last resort for boots that never confirm. A Debian `install` resets `boot.cfg` so that the freshly installed stage 0 boots. Serve a build with `python3 -m http.server --directory build` and point at `.../esp-arm64`. The stage-0 log lines (`osmx: stage 0 ...`) show in `pi5-tryboot.sh log`.

## Testing and benchmarking on the Pi

Over `ssh $O root@10.10.10.1`:

- `ostest`: ends in `ALL OSTEST PASSED`. It includes the AArch64 vector-register check: kernel code that touches q10..q31 makes it fail.
- `sqfs_test` (`SQFS_TEST PASS`), `bench`, `svc` (the services and their state), `ps`, `cat /net/status`, `lsblk`, `users`.
- `bench` numbers in December 2026, for comparison: vdso_clk 26 ns, null syscall ~124 ns, syscall ~163 ns, IPC round trip ~487 ns, stat ~1.8 us, read ~1.45 us, pipe ~3.8 us, spawn 1.6-2.2 ms (noisy), fs_small 24-31 us, fs_seqr ~6.2 us/op (552 MiB/s), fs_meta ~4.8 us. Run it two or three times; report the median and the spread.

## Mesh link and logins

- `net join` puts OSMX on the Phosphorus mesh (WireGuard, `lib/net.bi`) as `osmx-pi5`. Its config is `/disk/etc/mesh`, and its `private` line is a key: never read it. `net mesh` reloads the config.
- A `peer NAME PUBKEY MESH-IP ENDPOINT...` line in `/disk/etc/mesh` adds a direct WireGuard peer that bypasses the hub. mulab-02 has one over the cable (mesh ping about 0.3 ms instead of 64 ms). Only public keys go in these lines.
- Accounts: `users add NAME -a -n "Full Name"` prompts for the password. Never pass `-p` in a command that is logged, and never type a password for the user. sshd accepts passwords only for admin accounts, and keys from `/disk/etc/ssh/authorized_keys`. Accounts persist in `/disk/osmx/users`, falling back to `/disk/osmium/users`.
