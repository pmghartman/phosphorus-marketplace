# Build, test and deploy: x86-64, the VM, tickets

The Pi 5 is the main target ([Pi 5 workflow](pi5-workflow.md)). Every change also has to pass the x86-64 suite in QEMU, which runs on mulab-02. The live x86-64 VM (`osmiumd`) runs on mulab-01.

`terminal_run` calls end at 60 s: start builds and suites with `setsid ... > log 2>&1 < /dev/null &`, then poll the log.

## x86-64 build

```bash
PATH=/path/to/bic/dir:$PATH NO_SYSROOT=1 OSMX_VERSION=OSMX-1.1.0 ./tools/build.sh
```

- Flags: `NO_SYSROOT=1` skips the musl sysroot, `NO_BIC=1` skips the native `/bin/bic`, and `NO_OPM=1` skips opm packages. `INIT=smoke` builds a minimal kernel test image (it prints `smoke ok`).
- The kernel and init build with `-O3 --unchecked` and the userland 4-way parallel. Output goes to `build/esp/EFI/BOOT/BOOTX64.EFI` and `build/esp/osmx/{initrd,version}`.
- After a change to `sysroot/` (`osmium_syscall.c`, headers), remove `build/sysroot/lib/libosmium.a` and run `./sysroot/build.sh` on its own first.
- Cross-compile C/C++ with `tools/osmx-cc` / `tools/osmx-cxx`.

## The suite (QEMU, `tools/drive.py`)

```bash
python3 tools/drive.py -t 150 \
  -e 'uname -a' -e 'expect: osmx osmx' \
  -e 'ostest' -e 'expect: ok modular-exec' -e 'expect: ALL OSTEST PASSED' \
  -e 'rice --test' -e 'expect: RICE_TEST PASS' \
  -e 'desktop --test' -e 'expect: desktop: test frame ok'
python3 tools/drive.py -t 90 -e 'bench'
```

If the sysroot was built, add `c_posix_test` (`C_POSIX_TEST PASS`) and `cxx_test` (`CXX_TEST PASS`). Run one VM at a time on mulab-02, and never stop a QEMU you didn't start.

## Tickets and merging

1. Push your branch (`terminal_run` with `git: true`).
2. Open the ticket: `POST /repos/ryan/osmx/pulls` with `{title, head, base: "main", body}`. The body says what changed, why, and what was measured on the Pi and in the suite.
3. Merge it: `POST /repos/ryan/osmx/pulls/<n>/merge` with `{delete_branch_after_merge: true}`.

Call them tickets when talking to people. A body ends with the generated-by line and the session link. Commit messages carry the Co-Authored-By and session lines.

## The live VM on mulab-01 (osmiumd)

The checkout is `~/work/osmium-dev`, and the daemon is in `~/apps/osmiumd`. Never edit `~/src/osmium`, `~/src/osmium-preview`, `~/kvmtest`, or `disk.img` while QEMU runs.

1. Build `build/esp` there.
2. Stage it with `~/apps/osmiumd/osmiumd release build/esp`, then check that it was offered: `python3 tools/offer-update.py ~/.local/share/osmiumd/update.shm --status`. The guest's `osupdate` takes it in place (kexec, x86-64 only).
3. If the guest didn't take it, or osmiumd itself changed, send `quit` to the QEMU monitor (`~/.local/share/osmiumd/monitor.sock`), wait 3 s, then run `systemctl --user restart osmiumd.service`.
4. Check that `~/.local/share/osmiumd/kernel.log` shows no faults, that idle CPU is low, and that a monitor `screendump` shows a rendered desktop.

When `tools/osmiumd/` changes, rebuild the daemon: `bic build -o ~/apps/osmiumd/osmiumd.new tools/osmiumd/main.bi`, move it into place, and copy `deploy.sh`.

## Wiki

Through `git`/`git_read`: `/repos/ryan/osmx/wiki/pages`, `/repos/ryan/osmx/wiki/page/<name>`, `POST /repos/ryan/osmx/wiki/new`, and `PATCH /repos/ryan/osmx/wiki/page/<name>` with `content_base64`.
