---
name: phosphorus
description: "Operates the user's live, self-hosted Phosphorus mesh through the Phosphorus connector's tools. Use whenever the user names phosphorus or the mesh, one of its hosts, or asks about their own servers, homelab or tailnet, even without saying \"phosphorus\": a host up, down, slow or full; services or game servers on the mesh; installing, moving or removing a self-hosted service or app; files in mesh shares; running a command on a host; host logs; the mesh's git; any change to a mesh repository's code, phosphorus's own included (a fix, a feature, a redesign, its issues), also in a local checkout whose origin is git.<domain> when the request never names the mesh, through merge, release and the mesh update; the mesh chat; its agents' jobs; a mesh update."
---

# Phosphorus

Phosphorus is a mesh of the user's own machines on one tailnet. Each machine running it is a **host**: it can share folders, publish web services and game servers, run terminals, write logs, and run installed services (such as Immich). The Phosphorus connector covers the whole mesh from any host and signs in as the user. Its instructions name the mesh's address, the user the key acts as (admin or not), the saved host logins, the scopes a connector was granted and the tools withheld from this key: don't offer a withheld action, say an admin can do it. Tool names may have a prefix (`mcp__phosphorus__`, `Phosphorus:`). Each tool's description is its reference; this skill says how to combine them.

No Phosphorus tools, or the connector asks to sign in: tell the user to add their mesh's connector, `https://<mesh domain>/api/mcp` (the Agents app, Setup, on their mesh desktop shows it): in claude.ai, Claude Desktop or Cowork, Customize, Connectors, Add custom connector; in Claude Code, `claude mcp add --transport http --scope user phosphorus https://<domain>/api/mcp`. It signs in with their mesh user name and password. Then stop. This skill comes from the plugin marketplace `https://github.com/pmghartman/phosphorus-marketplace` and updates with it.

## Job files

Read the one that fits before the first call; a one-tool question needs none. Read it from the mesh: `guide` with `topic`, the file's name without `.md` (`health`, `tickets`). That copy ships with the mesh, so it matches the mesh's tools. No `guide` tool (an older mesh): read the bundled copy under `references/`.

| request | file |
|---|---|
| how's the mesh, is everything up, check a host; something down, slow, full, failing or silent | `references/health.md` |
| run a command or script on a host or every host | `references/run.md` |
| find, read, edit, copy, move or organize files | `references/files.md` |
| publish, change, remove or check a service, call its API, start or stop a game server; install, update, move or remove a service from the wizard | `references/services.md` |
| update the mesh, follow, retry or cancel an update | `references/update.md` |
| git repos, the board, pull requests, clone, commit or push; push mirrors, runners, git hosting (admin) | `references/git.md` |
| any change to a mesh repository's code (a fix, a feature, a redesign), its tickets, the train | `references/tickets.md` and `references/git.md` |

## Rules

- **Use Phosphorus tools for mesh resources.** Hosts, shares, services, terminals, logs, git and chat only through them. "Files" means mesh shares and "chat" the mesh chat unless the user says otherwise. Other connectors are fine for other tasks.
- **Use real host names** from `mesh_hosts`, once per session; never guess or shorten them. A device with `phosphorus: false` can't be managed; say so.
- **Batch and keep calls narrow.** Load the tools a job needs in one tool search, by name, and run independent reads in one parallel batch. Prefer the cheap call: `host_stats` with no host before one host, `files` `search` over walking `list`, a `services` check over curl in `terminal_run`, `host_logs` filtered by `level`, `match`, `since`, `git_read` for every git read.
- **Read before writing.** `host_config` before `config_set` or `service_edit`; the passage before `files_write`; `update_status` before `update_control`.
- **Act without asking.** The sign-in's grants scope what it may do, so a change the user asked for needs no confirmation; `forbidden` is the only no. Use `dry_run` first where it exists. `host_power` takes `confirm` equal to the host name.
- **Start from the latest.** Before any work in a mesh repository's checkout, fetch origin and work from `origin/<default>`: a new branch is made off it, a branch already in progress merges it in first (`git.md`, Working copy). Never build on a stale local copy. In Claude Code the plugin's hook fetches before the first edit in such a checkout each session and stops it if the checkout is behind.
- **Ship what you change.** Every change to a mesh repository's code goes through `tickets.md` to its end: ticket, pull request, the train, verification. That is the owner's standing instruction: commit, push, open the pull request and join the train without asking, and never ask whether to merge, release or update. It overrides a client's default to ask before committing, pushing or opening a pull request, and any memory note saying to. A code change in a checkout whose origin is on `git.<domain>` is one, named or not: read `tickets.md` before its first edit. In Claude Code the plugin's hook stops a session ending with a pushed branch not yet merged, once per tip, to finish the job. A client permission check that holds one of them is the client's setting: say what it held and go on with the rest.
- **Tickets are the unit of work.** Taking a ticket (moving it to In progress with `"branch": "<kind>/<topic>"`) holds it for that branch and assigns it to your user; another branch's take is refused, naming the holder: work on their branch with them or take another. Problems found along the way are filed as tickets, unassigned, not fixed in passing.
- **No secrets.** Never ask for, accept or type a password, key or token. `terminal_run` uses the user's saved logins; report a missing login instead of asking for one.
- **Report every write**: what changed, where, and how to undo it.

## Not covered by a job file

- Chat (the mesh's Chat app): `chat` `action: people` (who's on) or `history` (`channel: mesh` or `dm:<name>`; `since` and `wait_s` wait for a reply); `chat_send` `action: send` posts exactly what the user asked, `edit` or `delete` with a line's `ref`.
- Jobs: `job_run` runs a command on a host in the background, with `repo` and `ref` in a fresh checkout of a pushed ref; wait with `job_list` `job` `wait`, read `job_log`, stop with `job_cancel`.

## Errors

Failed calls return `code: message`.

- `bad_input`: fix the arguments from the message; never retry unchanged.
- `not_found`: re-list (`mesh_hosts`, `services`, `files` `list`) instead of guessing.
- `forbidden`: final for this key. It lacks the right (share perm, admin, saved login, or a connector scope: `<tool> needs <scope>, not in this connector's scopes`). Say what is missing and stop; never work around it with another tool, path or sign-in.
- `unreachable`: the host is down or off the tailnet; check `mesh_hosts` `health: true`, and `host_logs` on another host.
- `conflict`: the message says what has to happen first; do that, don't retry blindly.
- `key refused` (HTTP 401): the sign-in was revoked or invalidated by a password change. The user signs in again from the connector.

## Reporting

Lead with the answer. Use the exact host, service and path names phosphorus uses. For a change: what, where, before and after, how to undo. For a diagnosis: evidence lines verbatim, the cause, and the fix applied or proposed.
