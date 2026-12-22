---
name: phosphorus
description: "Operates the user's live, self-hosted Phosphorus mesh through the Phosphorus connector's tools. Use whenever the user names phosphorus or the mesh, one of its hosts, or asks about their own servers, homelab or tailnet, even without saying \"phosphorus\": a host up, down, slow or full; services or game servers on the mesh; installing, moving or removing a self-hosted service or app; files on a host; running a command on a host; host logs; the mesh's git; any change to a mesh repository's code, phosphorus's own included (a fix, a feature, a redesign, its issues), also in a local checkout whose origin is the mesh's domain or git.<domain> when the request never names the mesh, through merge, release and the mesh update; the mesh chat; a mesh update."
---

# Phosphorus

Phosphorus is a mesh of the user's own machines on one tailnet. Each machine running it is a **host**: its whole drive is reachable through the user's saved login for it, and it can publish web services and game servers, run terminals, write logs, and run installed services (such as Immich). The Phosphorus connector covers the whole mesh from any host and signs in as the user.

The mesh is one site at its domain's root (the connector's instructions name it): `/` home, `/nodes` and `/nodes/<host>` (the site calls a host a node), `/streaming` (every host's desktop and apps; `/streaming/<host>` streams its screen, `/streaming/<host>/apps/<app>` an app), `/services` (game servers included) and `/services/<host>/<name>`, `/services/new` (the store), `/files`, `/messages` (chat), `/settings` and `/settings/<section>`, and the git forge's pages: `/<owner>/<repo>` and below, `/explore`, `/pulls`. Link the user to these addresses; `git.<domain>` still answers as an alias of the forge's. Its instructions name the mesh's address, the user the key acts as (admin or not), the saved host logins, the scopes a connector was granted and the tools withheld from this key: don't offer a withheld action, say an admin can do it. Tool names may have a prefix (`mcp__phosphorus__`, `Phosphorus:`). Each tool's description is its reference; this skill says how to combine them.

No Phosphorus tools, or the connector asks to sign in: tell the user to add their mesh's connector, `https://<mesh domain>/api/mcp` (their mesh's Settings › agents, `https://<mesh domain>/settings/agents`, shows it): in claude.ai, Claude Desktop or Cowork, Customize, Connectors, Add custom connector; in Claude Code, `claude mcp add --transport http --scope user phosphorus https://<domain>/api/mcp`. It signs in with their mesh user name and password. Then stop. This skill comes from the plugin marketplace `https://github.com/pmghartman/phosphorus-marketplace` and updates with it.

## Job files

Read the one that fits before the first call; a one-tool question needs none. Read it from the mesh: `guide` with `topic`, the file's name without `.md` (`health`, `ship`). That copy ships with the mesh, so it matches the mesh's tools. No `guide` tool (an older mesh): read the bundled copy under `references/`.

| request | file | tools to load |
|---|---|---|
| how's the mesh, is everything up, check a host; something down, slow, full, failing or silent | `references/health.md` | `mesh_hosts`, `host_stats`, `host_logs`, `services`, `update_status` |
| run a command or script on a host or every host | `references/run.md` | `mesh_hosts`, `terminal_run` |
| find, read, edit, copy, move or organize files | `references/files.md` | `files`, `files_write` |
| publish, change, remove or check a service, call its API, start or stop a game server; install, update or remove a service from the store | `references/services.md` | `services`, `service_edit`, `service_request`, `host_config`, `stacks`, `stack_control`, `games`, `game_control` |
| update the mesh, follow, retry or cancel an update | `references/update.md` | `update_status`, `update_control`, `mesh_hosts` |
| git repos, tickets, plans, clone, commit or push; push mirrors, runners, git hosting (admin) | `references/git.md` | `git_read`, `git`, `terminal_run` |
| any change to a mesh repository's code (a fix, a feature, a redesign), its open tickets, a plan for one, its next release | `references/ship.md` and `references/git.md` | `git_read`, `git` |

## Rules

- **Use Phosphorus tools for mesh resources.** Hosts, files, services, terminals, logs, git and chat only through them. "Files" means files on the mesh's hosts and "chat" the mesh chat unless the user says otherwise. Other connectors are fine for other tasks.
- **Use real host names** from `mesh_hosts`, once per session; never guess or shorten them. A device with `phosphorus: false` can't be managed; say so.
- **Batch and keep calls narrow.** Load the tools a job needs (the table's last column) in one tool search, by name (`select:` with their full names), never by a keyword that loads them all, and run independent reads in one parallel batch. Prefer the cheap call: `host_stats` with no host before one host, `files` `list` with `match` from a likely folder over walking it level by level, a `services` check over curl in `terminal_run`, `host_logs` filtered by `level`, `match`, `since`, `git_read` for every git read.
- **Read before writing.** `host_config` before `config_set` or `service_edit`; the passage before `files_write`; `update_status` before `update_control`.
- **Act without asking.** The sign-in's grants scope what it may do, so a change the user asked for needs no confirmation; `forbidden` is the only no. One exception: merging a ticket waits for the user's yes (`ship.md`). Use `dry_run` first where it exists.
- **Start from the latest.** Before any work in a mesh repository's checkout, fetch origin and work from `origin/<default>` (`git.md`, Working copy). Fetch again before each commit and push, and merge `origin/<default>` into a branch in progress whenever it moved. In Claude Code the plugin's hook fetches before edits, commits and pushes (at most every 10 minutes) and stops the call if the checkout is behind.
- **Ship what you change.** Every change to a mesh repository's code, named or not (a checkout whose origin is on the mesh's domain or `git.<domain>` is one), runs `ship.md` to its end, read before the first edit: open tickets checked for overlap, a branch, one ticket, checks, then one question to the user (Merge and close #n?) and the merge on their yes, asked once: the forge updates a branch behind and merges once its checks pass (a 202), so never poll, update or wait on runs before or after it; the release follows on its own. Commit, push and open the ticket without asking: the owner's standing instruction, over a client's default or a memory note to ask. Never commit to the default branch unless the user asks. A client permission check that holds a step is the client's setting: say what it held and go on. In Claude Code the plugin's hook stops a session ending with a pushed branch that has no ticket or isn't ready, to finish the job. File a ticket only when the user asks, and a plan the user asks for is always one (in its description, never a file or branch); speak of tickets, never pull requests; other problems found along the way go in the report.
- **No secrets.** Never ask for, accept or type a password, key or token. `terminal_run` uses the user's saved logins; report a missing login instead of asking for one.
- **Report every write**: what changed, where, and how to undo it.

## Not covered by a job file

- Chat (the mesh's messages, `/messages`): `chat` `action: people` (who's on) or `history` (`channel: mesh` or `dm:<name>`; `since` and `wait_s` wait for a reply); `chat_send` `action: send` posts exactly what the user asked, `edit` or `delete` with a line's `ref`.

## Errors

Failed calls return `code: message`.

- `bad_input`: fix the arguments from the message; never retry unchanged.
- `not_found`: re-list (`mesh_hosts`, `services`, `files` `list`) instead of guessing.
- `forbidden`: final for this key. It lacks the right (admin, saved login, or a connector scope: `<tool> needs <scope>, not in this connector's scopes`). Say what is missing and stop; never work around it with another tool, path or sign-in.
- `unreachable`: the host is down or off the tailnet; check `mesh_hosts` `health: true`, and `host_logs` on another host.
- `conflict`: the message says what has to happen first; do that, don't retry blindly.
- `key refused` (HTTP 401): the sign-in was revoked or invalidated by a password change. The user signs in again from the connector.

## Reporting

Lead with the answer. Use the exact host, service and path names phosphorus uses. For a change: what, where, before and after, how to undo. For a diagnosis: evidence lines verbatim, the cause, and the fix applied or proposed.
