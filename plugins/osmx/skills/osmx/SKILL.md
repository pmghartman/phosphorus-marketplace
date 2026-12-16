---
name: osmx
description: Develop, build, test, benchmark and deploy OSMX (Open Systems, Modular eXecution), the Bismuth capability microkernel and its modular userland (ryan/osmx). Development runs on a Raspberry Pi 5 (mulab-pi5, OSMX booted natively with Debian as the fallback), built on mulab-02; the x86-64 QEMU suite and the live osmiumd VM on mulab-01 are the second target. Use for any work in an osmx checkout, .bi kernel or userland code there, svcd services, osupdate, the Pi 5 trial boot, OSMX's mesh (WireGuard) link, or benchmarks of OSMX.
---

# OSMX development

OSMX is a capability microkernel written in Bismuth (`.bi`, compiled by `bic`) with its drivers and services in user space. Load the **bismuth** skill before writing `.bi` code, and use the **phosphorus** connector for shells (`terminal_run`), tickets and merges (`git`, `git_read`).

## Where the work happens

| Host | Role |
|---|---|
| `mulab-pi5` | The development machine: a Raspberry Pi 5 that boots OSMX natively (AArch64). Debian on the same SD card is the fallback and the install path. On the mesh it is `osmx-pi5` while OSMX runs. |
| `mulab-02` | Builds (bic, LLVM tools), runs the x86-64 QEMU suite, serves builds to the Pi over HTTP. Cabled directly to the Pi: mulab-02 is `10.10.10.2`, the Pi (OSMX or Debian) `10.10.10.1`. |
| `mulab-01` | The live x86-64 VM (`osmiumd`) and the long-lived checkout `~/work/osmium-dev`. Leave that checkout's branch alone unless the work is there. |

Work in a clone of your own on mulab-02 (`git clone https://philab.io/ryan/osmx.git`), with a bic built from ryan/bismuth beside it. Run long builds detached (`setsid ... &`) and poll: a `terminal_run` call ends at 60 s.

## Rules

- Plain, direct wording everywhere: code, comments, UI text, commits, tickets, wiki.
- Branches are `<kind>/<topic>`. Work goes through tickets on the mesh git (never GitHub). Commit as `ryan <ryan@git.philab.io>`, and merge to main once the checks below pass.
- Debian on the Pi is the fallback: never overwrite or repartition its partitions, and leave the USB stick alone. `config.txt` boots OSMX and `tryboot.txt` Debian. `vcmbox debian` (in OSMX) resets into Debian; a plain reboot from Debian returns to OSMX.
- Credentials stay off the page: the mesh join key, WireGuard private keys (`private` in `/disk/etc/mesh`, Phosphorus' `mesh/key.json`) and passwords are never read, printed or stored by you.
- Stop only the processes you started, by pid. Never use `pkill -f`. Run one test VM at a time on mulab-02.
- Cast raw code addresses (vDSO, stubs) with `extern c fn(...)`, never a fat `fn(...)`.
- Polling loops in block drivers yield with `s.yieldNow()`, never `os.sleep()` (a sleep mid-request can deadlock against init).
- Kernel code on AArch64 may use only v0..v9: the trap path saves just those on entry (`tools/check-arm64-vregs.sh` fails the build otherwise).
- Any change under `kernel/` type-checks for both architectures: `bic check --target uefi --arch arm64 -I . -I kernel kernel/arm64/main.bi` and the x86-64 build.
- Don't loosen a service's hardening (sandbox, limits) to make something work.

## The loop

1. Branch from main in your clone on mulab-02.
2. Type-check as you go: `bic check --target uefi --arch arm64 -I . <file>` (kernel: `-I . -I kernel kernel/arm64/main.bi`).
3. Build for the Pi and try it there ([Pi 5 workflow](references/pi5-workflow.md)). A change to one userland program needs no reboot: `osupdate install NAME http://...` on the Pi. A kernel, init or svcd change goes through a trial boot.
4. Before the ticket: on the Pi, `ostest` (ALL OSTEST PASSED) and `bench` against the last numbers; on mulab-02, the x86-64 suite (ALL OSTEST PASSED, RICE_TEST PASS, desktop test frame ok) ([build, test and deploy](references/build-test-deploy.md)).
5. Push, open the ticket with what changed and the measured results, merge, and leave the Pi running the merged build.

## Repository map

| Path | Role |
|---|---|
| `abi/` | Kernel/user contracts: `sys.bi` (syscalls, `PROC_*`, caps, vDSO offsets), `pe.bi`, `initrd.bi`, `wm.bi`, `input.bi` |
| `kernel/` | Shared and x86-64 kernel (`main`, `code`, `percpu`, `trap`, `sched`, `ipc`, `vspace`, `cspace`, `destroy`, `invoke`, `futex`, `root`, `kexec`) |
| `kernel/arm64/` | AArch64: `main`, `code`, `trap`, `stubs.S` (trap entry, IPC fastpath; `stubs.bi` is generated), `vspace`, `mmu`, `gic`, `percpu`, `trial.bi` (Pi trial boot), `fw`, `rtc`, `con`, `vdso_bytes.bi` |
| `lib/` | `os`, `sys`, `fsserver`, `ring`, `pager`, `pci`, `mmio`, `net` (TCP/IP, WireGuard mesh), `netd` (client), `sdhci` (Pi SD), `sqfs*` (the /disk filesystem), `vcmbox` (VideoCore mailbox), `users`, `config`, `theme`, `gfx`, `text`, GPU and NIC drivers |
| `user/` | `init` (root task, VFS, pager), `svcd` and `svc`, `osh` (the shell, also /bin/sh), `netd`, `net`, `sqfsd`, `tmpfs`, `osupdate`, `bootok`, `vcmbox`, `sshd`, `users`, `desktop`, `afterglow`, `vncd`, `usbinput`, `ostest`, `bench`, `sqfs_test`, `coreutils`, `opm`, `rice` and more |
| `etc/` | `services/*.svc` (svcd manifests), `osh/start.osh`, `motd` |
| `tools/` | `build.sh` (x86-64), `build-arm64.sh`, `pi5-tryboot.sh`, `pi5-repart.sh`, `pi5/` (trial.conf, UEFI watchdog patches, disk files), `drive.py` (QEMU driver), `arm64-stubs.py`, `check-arm64-vregs.sh`, `osmiumd/`, `offer-update.py` |
| `tools/claude-skill/osmx/` | This skill. Update it in the same ticket as a change that makes it wrong |

## References

- [Pi 5 workflow](references/pi5-workflow.md): building, the trial boot, deploying, updating without a reboot, testing and benchmarking on the Pi, the mesh link, logins.
- [Build, test and deploy](references/build-test-deploy.md): x86-64 build and QEMU suite, the osmiumd VM on mulab-01, tickets and the wiki.
- [Kernel and ABI](references/kernel-and-abi.md): syscalls, `PROC_*`, fastpaths on both architectures, FP/SIMD state.
- [Drivers and services](references/drivers-and-modules.md): init, svcd, namespaces, capctl, netd and the mesh, /disk, osupdate.
- [Desktop and ricing](references/desktop-and-ricing.md): compositor, `abi/wm.bi`, `rice`, persistence paths.
