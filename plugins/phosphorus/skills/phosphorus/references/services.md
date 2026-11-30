# Services

## Web services and games

Publish, change, remove or check a web service, call a service's API, and start or stop a game server.

Each host detects web servers listening on it and lists them for an admin to publish (as discovered apps). Publishing stores the port as the host's record in the mesh store, behind the phosphorus login. Removed records stay removed. Pages for wizard-installed services are managed with `stacks` and `stack_control` instead of `service_edit`. With a domain and certificate (Settings › Domain) a service gets `<name>.<domain>`, or a path if another host already uses that name. Check `services` first.

- Read first, in parallel: `services`, `host_config` on the host.
- Publish or change: `service_edit` `host`, `name` (lowercase, digits, -), `port`, `public`; the scheme is sniffed. `dry_run: true` first, show the diff, then apply once the user agrees. `public: true` puts it on the internet; only when asked. Either way the proxy tells the service who is signed in: `X-Phosphorus-User` (and `X-Phosphorus-Admin: 1`), absent for visitors not signed in.
- Remove: `service_edit` `remove: true`, dry run first.
- Verify: `services` `host` `name` until it listens and is published, then the URL from `services`.
- Game: `games` `action: list` to find it, `game_control` `action: start` or `stop`, then `games` `action: log` if it doesn't come up.
- API: `service_request` `service`, `path`, `method`, `body`; `headers` for the service's own token only when the user gave one.

## Installed services (the wizard)

Install, update, move or remove a wizard service.

A wizard service is a Docker Compose stack an admin installs on one host (the active host) plus optional standbys, which hold a copy of its data and take over if the active host goes down. Its page is published as `<id>.<domain>` (plus aliases). Data is stored in `<phosphorus>/stacks/<id>/data` on each host with a copy.

- Read first, in parallel: `stacks` `action: list`, `mesh_hosts`.
- Find it: `stacks` `action: catalog` `q`, then with `source` and `ref` for its page: env fields, web port, data, and the check (`verdict`, why each host fits or not).
- Install: `stacks` `catalog` with `env` to check the values, then `stack_control` `install` with `source`, `ref`, `active`, `standbys`, `env`. Blank secret fields are generated; never invent a password. Follow `stacks` `list` until the active copy is running and healthy, then `services` for its URL.
- Update: `stack_control` `update` `id`. Remove: `remove` `id`; data is kept unless the user says to delete it (`keep_data: false`, which can't be undone).
- Failover: `standbys` sets the hosts with a copy; `move` `to` a standby switches the active host manually.
- Importing data from an old install: stop the old one, copy its data into the stack's data folder on the active host with `terminal_run`, then install. A removed stack's data stays there for a reinstall.
- Chat, Games, Git, Drive and the Viewer are built in and always on, carrying the phosphorus version: nothing to install or remove.

`stack_control` acts at once on what the user asked for that service and host; it needs no further approval.
