# Mesh health

Check how the mesh is, or find why a host, service or game server is down, slow, full or failing.

## Status

Health summary of the whole mesh, or of one named host. Read only.

1. In one parallel batch: `mesh_hosts` `health: true`, `host_stats` with no host, `services`, `stacks`, `update_status`.
2. A host named, or one flagged below: `host_stats` on it and `host_logs` on it with `level: error`, `since: 1h`, `lines: 50`.

A host's role (its page, `Role`): a **gateway** takes the mesh's traffic in at its public address, a **replica** keeps a copy of the forge and the settings, any other is just a **host**. A gateway on a server with a public address of its own (a VPS) runs no apps: it passes the site on to a node with a git copy first, then any other, and says `gateway: true` in its record; give it a git copy, a runner, a service or a game and it runs its apps again a minute later. A person at home reaches a node there without a gateway: the site moves a browser to `<host>-lan.<domain>` by itself, and with every gateway down `http://phosphorus.local` finds a node on the LAN.

Report a compact table: host, answering, version, net ms (`netMs`, the tunnel round trip; `opMs` is how long the host took to answer, its load included), edge, cpu, mem, disk. Under it, one line for each thing wrong: a host down or on another version (an Intel Mac stays on the last release built for it), disk over 85%, memory over 90%, swap over 50%, a gateway whose dns or https isn't serving (`edge` says why), an installed service whose active copy isn't running or healthy, or a copy with an error, an update running or failed. End with the next step for each.

## Diagnose

Find the cause of a broken, slow, full or unresponsive host, service or game server from its health, stats and logs.

1. Resolve the target from `mesh_hosts` and `services`, in parallel. Ask only if it stays ambiguous.
2. Gather in parallel, as they apply:
   - host slow or full: `host_stats` on it (cpu, memory, disk with percents, parts, top processes, and `usage`: its phosphorus folder by state, cache and data folder, app and stack), `host_logs` `level: warn` `since: 2h`
   - host not answering or links slow: `mesh_hosts` `health: true` (answering? `netMs` against `opMs`: a high `opMs` with a low `netMs` means the host is slow and the network is fine; its `tunnel` lists each peer's `path`: `direct`, `relay`, `hub` (through a gateway) or `down`), then `host_logs` `source: net` `since: 2h` on it and on the gateway it goes through: path and endpoint changes are logged there
   - service: `services` `host` `name`, `host_config` (its entry in `services`), `host_logs` `match: <name>` `since: 2h`
   - game: `games` `action: list`, then `action: log`
   - mesh tunnel down or waiting: `host_logs` `source: net` `since: 2h` shows the cause (gateway response, tunnel device). A host whose UDP can't reach a gateway on port 41641 falls back to the https relay at the mesh's domain. On Windows the tunnel driver, wintun, is downloaded into `state/cache/tools`; a `couldn't fetch` error clears with `host_power` `restart` once the host can reach wintun.net
   - domain or public URL: `mesh_hosts` `health: true` `edge` on each gateway (dns, https and public ports), `host_logs` `match: edge` `since: 2h` there. If the domain still points elsewhere, set the nameservers shown in Settings › domain and DNS (`/settings/domain`) at the registrar; the certificate is issued after that delegation
   - gateway (Network › Devices, `/?show=devices`): `mesh_hosts` `health: true` `control` (`url` is the mesh's domain, `host` the gateway answering it, `serving` its state), `host_logs` `source: net` `since: 2h` there. A host that left the mesh rejoins with a new `MESH_KEY` in its `.env` on next start
   - git: `git_server` for its database copies and runners, and `storage`: each copy's `appdata/git` by part and what the storage sweep will free (`unused`); `host_logs` `match: git` `since: 2h`
3. Narrow with more `host_logs` (`match` on the first error, an earlier `since`) or a read-only `terminal_run`: `systemctl status`, `ss -ltnp`, `journalctl -u ...`, and for a full Linux disk `df -h; du -xh --max-depth=2 / 2>/dev/null | sort -h | tail -20`.
4. Confirm a past error still matters before calling it the cause: a later success line, or the current `services` check or `mesh_hosts` health.
5. Report the cause, the evidence lines verbatim, and the fix. Apply one (`service_edit`, `config_set`, `host_power` `restart` for phosphorus or `reboot` for the machine) only on the user's word, `dry_run` first where it exists, then verify with a `services` check or `host_stats`.
