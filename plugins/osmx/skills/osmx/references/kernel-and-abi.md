# OSMX Kernel & ABI Reference

## Syscalls (`abi/sys.bi`)

- `0..6`: IPC - `SYS_SEND`, `SYS_NBSEND`, `SYS_CALL`, `SYS_RECV`, `SYS_NBRECV`, `SYS_REPLY`, `SYS_REPLY_RECV`
- `7`: `SYS_YIELD`
- `8`: `SYS_DEBUG_WRITE`
- `9`: `SYS_CLOCK` (`0` = monotonic ns, `1` = TSC Hz, `2` = wall Unix ns)
- `10`: `SYS_DEBUG_HALT`
- `11`: `SYS_KSTAT` (per-CPU `syscalls`, `switches`, `ipis`, `wakeLocal`, `wakeRemote`, `shootdowns`, `zeroedIdle`, `zeroSkipped`, `threads`)
- `12`: `SYS_TRACE` (`TR_SYSCALL`, `TR_IPC`, `TR_SWITCH`, `TR_FAULT`, `TR_IRQ`)
- `13`: `SYS_TLS` (`0` = read the thread pointer (FS base / TPIDR_EL0), `2` = read `ipcBufVaddr`)
- `14`: `SYS_FUTEX`

Capability methods (`UNTYPED_RETYPE`, `CNODE_*`, `TCB_*`, `PAGE_MAP`/`PAGE_UNMAP`/`PAGE_WRITE`, `TABLE_MAP`/`TABLE_UNMAP`, `IRQ_*`, `IOPORT_*`) use `SYS_CALL` on capability slots.

## Process & Modular Execution IPCs (`user/init/main.bi`, `user/init/procs.bi`, `lib/os.bi`)

Standard lifecycle & VFS/memory: `PROC_EXIT`, `PROC_GROW`, `PROC_SPAWN`, `PROC_WAIT`, `PROC_GETPID`, `PROC_LIST`, `PROC_KILL`, `PROC_MAP_DEVICE`, `PROC_IOPORT`, `PROC_IRQ`, `PROC_ALLOC_DMA`, `PROC_MEMINFO`, `PROC_REGISTER`/`UNREGISTER`/`LOOKUP`/`SERVICE_INFO`, `PROC_BOOTINFO`, `PROC_SLEEP`, `PROC_UPTIME`, `PROC_NEW_OBJECT`, `PROC_SHM_*`, `PROC_THREAD*`, `PROC_KEXEC`, `PROC_PAGER_*`, `PROC_MMAP`, `PROC_MUNMAP`, `PROC_MPROTECT`.

Per-module execution controls:
- `PROC_SET_SCHED` (`36`): `(pid, priority 1..120 or -1 keep, affinity -1|cpu or -2 keep)` -> `os.setSched(pid, prio, aff)`.
- `PROC_SCHED_INFO` (`37`): `(pid)` -> `0, priority, affinity, cpu, state, cyclesNs` -> `os.schedInfo(pid)`.
- `PROC_SET_LIMIT` (`38`): `(pid, memLimitBytes)` (`0` = unlimited) -> `os.setLimit(pid, bytes)`. Enforced in `grow()`, `mmapAnon()`, `pageInProc()`, and `mapPagerPage()`. Child spawns inherit `memLimit`; `vfs.sandboxed` callers can only lower priority or tighten caps on self/descendants.
- `/proc/modules`: live table (`NAME OWNER GEN PRIO CPU RSS_KB LIMIT_KB`).

## x86-64 Kernel Fastpaths & Invariants

- **vDSO clock & fixed-point TSC (`tools/vdso.S`, `kernel/apic.bi`, `kernel/root.bi`, `lib/os.bi`)**: `apic.calibrate()` precomputes 32.32 `tscMult` so `apic.ticksToNs()` avoids integer division. `kernel/root.bi` writes `tscHz`/`tscMult` to `VDSO_DATA_TSC_HZ` (`0xf00`) and `VDSO_DATA_TSC_MULT` (`0xf08`) for zero-syscall `os.fastNanos()` via `sys.VDSO_CLOCK`. Cast raw address with `extern c fn() : int`.
- **Direct `Tcb.fx` & `sysretq` (`kernel/code.bi`, `kernel/sched.bi`, `kernel/percpu.bi`)**: On x86-64 (`DIRECT_FX = true`), traps `fxsave64`/`fxrstor64` directly to/from `Tcb.fx` (`OFF_TCB_FX = 784`, 16-byte aligned) skipping 512-byte frame copies (`!code.DIRECT_FX` guards frame copy paths). `VEC_SYSCALL` exits via `sysretq` when canonical user RIP & `!TF`. `TCB_WRITE_REGISTERS` (`kernel/invoke.bi`) must zero `x.regs[code.F_VECTOR] = 0` so new/reused threads return via `iretq` (preserving `RCX = ARG0`).
- **CPUID gating (`kernel/percpu.bi`)**: `core.cpuid(u32(0/1/7), u32(0), ...)` enables `CR4.FSGSBASE` (`0x10000`) and `CR4.PCIDE` (`0x20000`) when supported; raw machine stubs (`wrfsbaseFn`, `invlpgFn`) use `extern c fn`.
- **Assembly `SYS_CLOCK`, `SYS_TLS`, `SYS_CALL`, `SYS_REPLY_RECV` (`kernel/code.bi`)**:
  - Per-CPU `SYSCALL_STRIDE = 256` data block at `stackTop` (`[0]=cpu.index`, `[8]=cpuPtr`, `[16]=scBase`).
  - `trap.initFast()` validates `Cpu`, `Cpus`, `Tcb`, `Sched`, and `Apic` struct byte offsets at boot - keep `kernel/code.bi` `OFF_*` constants synced (`CAP_CNODE = 5`, `CAP_ENDPOINT = 2`).
- **PCID, `INVLPG`, batched shootdowns, missing-table hints (`kernel/vspace.bi`, `kernel/cspace.bi`, `kernel/destroy.bi`, `kernel/invoke.bi`)**:
  - `vspace.load` and `code.bi` use epoch-guarded 12-bit PCIDs with `NOFLUSH` (`bit 63`); `shootdown()` increments `sched.epoch` and toggles `CR4.PGE` (`flushAllPcid`).
  - Single-frame `unmap()` when `batchDepth == 0` and no other CPU holds `pml4` runs local `INVLPG` (`invlpgFn`). `revokeCap` and `CAP_CNODE` destroy wrap `vspace.beginBatch()` / `endBatch()`.
  - `mapFrame()` returning `ERR_TABLE_MISSING` sets `MR0 = vspace.missingTableKind(...)` (`CAP_PDPT`/`CAP_PD`/`CAP_PT`).
- **Tickless idle (`NOHZ_IDLE`)**: `kernel/trap.bi` calls `apic.stopTimer()` when `c.current == 0` and (`c.index != 0 || futex.st().timedCount == 0`), crediting missed `ticks`/`idleTicks` from `c.idleSince` on wakeup. `futex.wait` wakes CPU 0 via `percpu.clockIdle()` hook (`false` on `arm64`) if `timedCount == 1`.

## AArch64 kernel (`kernel/arm64/`)

The Pi 5 runs this one. A change under shared `kernel/` (`sched`, `invoke`, `cspace`, `destroy`, `futex`, `ipc`) must type-check and run on both architectures:

```bash
bic check --target uefi --arch arm64 -I . -I kernel kernel/arm64/main.bi
```

- **Machine code (`stubs.S` -> `stubs.bi`)**: the vectors, `trap_common`, `user_enter`, EL2->EL1 setup, secondary-CPU entry, GICv3 helpers and the IPC fastpath. `stubs.bi` is generated and checked in: after editing `stubs.S`, run `tools/arm64-stubs.py` (LLVM's `llvm-mc` on PATH) and commit both files. Offsets of labels used from Bismuth (for example `stubs.FX_FLUSH_HIGH`) come from the generated file.
- **IPC fastpath (seL4-style)**: `SYS_CALL` / `SYS_REPLY_RECV` between threads that are ready is handled in `stubs.S` without entering Bismuth. It saves and loads the full q0..q31 of both threads itself.
- **FP/SIMD state (partial save)**: on entry from EL0 the trap path saves only q0..q9 into the current thread's FP area (the per-CPU fx slot, `code.fxSlot(cpu)`), and on exit restores only q0..q9 if the thread didn't change. q10..q31 stay live in the registers until another thread is switched in: then `trap.bi` calls `fx_flush_high` on the old thread's area before `code.setFxSlot`. That is why kernel code may use only v0..v9; `tools/check-arm64-vregs.sh` checks the built kernel, and ostest's vregs test checks the behaviour. Lazy FP switching (trap on first use) was considered and rejected: LazyFP (CVE-2018-3665) leaks register state across processes.
- **vDSO clock**: `tools/vdso-arm64.S` -> `kernel/arm64/vdso_bytes.bi` (generated by `tools/vdso-arm64.sh`) reads CNTVCT_EL0 in user space; `os.fastNanos()` is about 26 ns on the Pi.
- **Big kernel lock**: per-CPU trap state such as the fx slot changes only under `st().bkl`.
- **Memory**: user pages are mapped PXN with UXN clear, so EL0 can run code from `mmap`ed pages and the kernel can't. `gic.bi` drives the interrupt controller (GICv2 and v3). PSCI starts the secondary CPUs (`trial.conf` `cpus=`).
- **Trial boot (`trial.bi`)**: reads `trial.conf`, feeds the PM watchdog, writes its console into the ramoops zone, and resets into Debian (setting the tryboot flag) when the trial time runs out, the system stops, or no confirmation arrives in time.
- `kernel/arm64/kexec.bi` refuses: there is no in-place kernel replacement on AArch64. A new kernel needs a reboot.
