# Drivers, Root Task & Modular Services

## Root Task (`user/init/`)

- **Concurrency (`user/init/main.bi`)**: `init` runs a main request loop and a dedicated `initPager` thread (`PAGER_PRIORITY = 128`, `SLOT_PAGER`) sharing `System` under `lockState()`/`unlockState()`. Mounted filesystem calls (`serverCall*`) release the lock before IPC so filesystem servers can page-fault or `PROC_GROW` without deadlocking.
- **Hot paths**: `answer1`/`answer2`/`answer6` write replies directly into `stash()` (zero heap `List<int>` allocation) sent via the next `SYS_REPLY_RECV`. `retry()` skips scanning waiters via `pendingIo` and `minSleep` + `s.fastNanos()`. `alloc.mapIn()` allocates only the missing table kind returned in `MR0`. `procs.bi` caches parsed `/bin/` images in a 16-entry circular cache (`imgCache`).
- **POSIX C/C++ support**: Anonymous `PROC_MMAP` / `PROC_MUNMAP` / `PROC_MPROTECT`, futex waits/wakes (`futexWait`/`futexWake`), and `SYS_TLS` backed by `sysroot/src/osmium_syscall.c`.

## Service Supervision (`user/svcd/`, `/etc/services/*.svc`)

`svcd` starts services in `after` order, manages restarts (`always`, `on-failure`, `never`), exposes control via `svc <status|start|stop|restart|reload|log>`, and configures modular execution & namespaces per service:

```text
exec /bin/netd
restart always
after run
priority 105          # 1..120
cpu -1                # -1 = any, or 0..ncpus-1
memlimit 64           # MiB frame cap (0 = uncapped)
sandbox yes           # optional ns options: sandbox, root, bind, tmp, hide
log console           # default /var/log/<name>.log
keep yes              # logkeep also keeps it on /disk/var/log/boot (prev: the boot before)
env KEY=VALUE
enabled no
```

Manifests are read from `/etc/services/*.svc` (the boot archive's `etc/services/`) and `/disk/etc/services/*.svc` (the machine's own). The `svc` endpoint takes labels 1 list, 2 start, 3 stop, 4 restart, 5 status (its text includes `  exec    ...` and the state), and 6 reload. A service without `sandbox` runs in the global namespace 0, which every non-sandboxed process shares.

`/var/log` is init's ramfs: a reboot clears it. `logkeep` (`etc/services/logkeep.svc`) appends the kernel's log (klog's 64 KiB kept ring, read with a trace capability: `s.klogRead`, SYS_TRACE `TRACE_KLOG`) and every `keep yes` service's log (net) to `/disk/var/log/boot/<name>.log` every 2 s, each line stamped `YYYY-MM-DD HH:MM:SS +secs.ms`; a new boot moves them to `/disk/var/log/prev/`, a file past 2 MiB to `.log.1`. After a hang: `svc log kernel 200 --prev`, `svc log net 200 --prev`.

Services on the Pi: `run` (tmpfs /run), `bus` (busd), `net` (netd), `usbinput`, `bootok` (confirms the trial boot), `overrides` (`osupdate apply --boot`), `update` (osupdate: the VM update channel, which exits on the Pi), `phosphorus` and `phosphorus-update` (the Phosphorus host and its update agent, written by `phos start` once `opm install phosphorus` and `phosphorus-install` installed it), and the machine's own `diskcheck` (runs `/disk/etc/diskcheck.osh` with osh, which starts sshd, vncd and tcpecho).

## Runtime Inspection & Isolation (`capctl`, `ns`)

- `capctl modules`: prints `/proc/modules` (`NAME OWNER GEN PRIO CPU RSS_KB LIMIT_KB`).
- `capctl services` / `capctl caps`: lists registered services and slot capabilities.
- `capctl sched PID PRIO [CPU]` / `capctl limit PID MB`: adjusts live priority/affinity/memory cap.
- `capctl swap NAME CMD...`: starts a replacement service waiting for registration generation bump.
- `capctl run [-s] [-p prio] [-c cpu] [-m mb] [-b src:dst]... [-h path]... [--] CMD...`: launches an isolated/sandboxed module with applied limits.
- `ns [bind <old> <new> | hide <path> | unbind <path> | run ...]`: per-process VFS namespace operations.

## Updating programs in place (`user/osupdate`)

`/bin` is the boot archive, a ramfs loaded from the boot partition. `PATH` is `/bin:/disk/bin`, so `/bin` wins. `osupdate install NAME FILE|URL [SHA256]` keeps a newer copy in `/disk/osmx/bin`, binds it over `/bin/NAME` in namespace 0 (`os.bind`; spawn resolves through binds), and restarts the running services whose exec is `/bin/NAME`. `osupdate list` shows the overrides and `osupdate revert NAME` undoes one. init, svcd, sqfsd and tmpfs start before /disk and are refused: changing them takes a new boot archive. On x86-64 VMs, plain `osupdate` (the `update` service) also takes whole kernel updates from the host over ivshmem and kexecs them.

## Network (`user/netd`, `lib/net.bi`, `user/net`)

- netd owns the NIC (on the Pi, RP1's Cadence GEM, interrupt driven through MSI-X), DHCP, ARP and DNS, and serves `/net` (`cat /net/status`). Clients use `lib/netd.bi`; `netd.httpRequest(method, url, headers, body, room)` makes HTTP(S) requests, where `room` is the shared memory for the reply (default 512 KiB; init grants up to 32 MiB).
- The Phosphorus mesh is WireGuard in `lib/net.bi`. `net join` writes `/disk/etc/mesh` and `net mesh` reloads it. `peer NAME PUBKEY MESH-IP ENDPOINT...` lines there add direct peers that bypass the hub; endpoints are learned as peers roam, and a peer is accepted only from its own mesh IP. `net join` keeps existing peer lines.
- `net get|post URL` is the shell's HTTP client, and `ping` is available.

## Storage (`/disk`)

`sqfsd` serves SqFS volumes (`OSMSQ002`) over AHCI, NVMe, virtio-blk, or the Pi's SD (`lib/sdhci.bi`, fenced to OSMX's own partition by trial.conf). Use `sqfs_test` to test it and `lsblk` to see the devices. A program persists state under `/disk/osmx/...`, falling back to `/disk/osmium/...`, and must call `os.sync()` after writes that need to survive a reset.

## Drivers, SHM, and Linux Ports

- **Filesystem servers**: Subclass `fsserver.Server` (`lib/fsserver.bi`) and call `serve(server, mountpoint, name)` (examples: `user/tmpfs/`, `user/gsmd/`, `user/netd/`; the disk is `sqfsd`, which init starts as `sqfsd --auto /disk`).
- **SHM rings & user pagers**: Use `lib/ring.bi` (`0`-syscall SPSC rings over `PROC_SHM_*`) and `lib/pager.bi` (`PROC_PAGER_ATTACH` / `WAIT` / `RESOLVE`).
- **Hardware access**: Use PCIe ECAM via `lib/pci.bi`, fenced accesses via `lib/mmio.bi`, and `os.allocDma()` / `os.mapDevice()` / `os.irq*()`.
- **Porting Linux drivers**: Use `ryan/bisect` to translate Linux C driver sources to Bismuth, then adapt device/DMA/MMIO calls to `lib/{pci,mmio,os}.bi` and poll with `s.yieldNow()`.
