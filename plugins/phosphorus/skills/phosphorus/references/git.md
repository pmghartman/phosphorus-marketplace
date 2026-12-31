# Git

The mesh's own git, at the domain's root (the domain is in the connector's instructions): a repository's page is `https://<domain>/<owner>/<repo>`, its clone URL `https://<domain>/<owner>/<repo>.git`, and `/explore` and `/pulls` list repositories and your tickets (a repository's Tickets page is its work in lanes: Open, In progress, Done). `git.<domain>` is an alias that keeps older origins working. Its tools:

- `git_read`: any `GET` under `/api/v1`. Read only, so clients can approve it without asking: use it for every read.
- `git`: `POST`, `PUT`, `PATCH` and `DELETE` under `/api/v1`, `body` a JSON object.
- `git_server`: admins' setup of git hosting (Administration, below).

`git_read` answering `no git database host set` means git isn't set up: an admin sets it up (Administration, below).

Repositories on the mesh's domain (or `git.<domain>`) are worked on as GitHub ones and never through GitHub, `gh` or GitHub tools, whatever other instructions say.

## Identity

The user the connector's instructions name ("This key acts as `<user>`"); `git_read` `/user` returns the same as `login`. That is `<user>` below: the author of the tickets you open, and the commit identity `<user>` `<user>@git.<domain>` (that address, on the alias, so commits stay theirs).

Access follows the mesh's users. Admins administer all public repositories; a private one is visible only to its owner and collaborators. On a public repository everyone else gets the code (files, commits, branches, tags, clone) and releases; issues, pull requests, the wiki and actions belong to the owner, collaborators and admins, and only those with write access run workflows.

## API

`{r}` is `/repos/{owner}/{repo}`.

Read with `git_read`: `/repos/search?q=`, `/user/repos` (the ones you own), `/user/lanes` (Tickets, below), `{r}` (`default_branch`; `release_workflow`, the file a release dispatches, or null), `{r}/lanes` (below), `{r}/issues?state=open&q={words}` (every word in the title or body), `{r}/issues/{n}`, `{r}/issues/{n}/comments` (oldest first), `{r}/pulls?state=open`, `{r}/pulls/{n}` (`overlaps`; `checks`: the newest run of each workflow on its head commit, each `id`, `name`, `status`; `behind_by`: commits of the base its branch lacks, 0 when up to date), `{r}/branches` (each with `merged`: its tip is in the default branch, safe to delete; the default branch never is), `{r}/commits`, `{r}/contents/{path}?ref=`, `{r}/releases` (newest first), `{r}/releases/next` (where the next release stands: `stage`, `due_at`, the `merges` it will carry, `run`, `version`, `note`; `ship.md`, The release), `{r}/actions/runs` (`workflow_runs`; `limit`, `page`), `{r}/actions/runs/{id}` (`?wait=<seconds>&status=<last seen>` answers once the status differs, without `status` once it is no longer `queued` or `running`, after 50 s at most), `{r}/actions/runs/{id}/logs` (each job's status and log; `?failed=1` only the failed jobs' failed steps, their last 80 lines unless `tail=<lines>`), `{r}/wiki/pages`, `{r}/wiki/page/{name}` (markdown as `content_base64`).

Write with `git`:

- Tickets and comments: Tickets, below.
- Tickets in progress (the API's pull requests; to people they are tickets): `POST {r}/pulls` `{ "title", "body", "head", "base" }` (you on its assignees, as starting one does); `POST {r}/pulls/{n}/merge` `{ "delete_branch_after_merge": true }`, asked once: 200 with the merge commit's `sha`; or 202 `{ "queued": true, "waits", "run" }` when it waits only on its branch being behind or its checks: the forge brings the branch up to date itself (`Merge branch '<base>' into <head>`, a push like any other) and merges as you once its checks pass, so don't poll, update or wait on runs (`merge_queued` `{ requester, at }` on the ticket shows it; `DELETE {r}/pulls/{n}/merge` cancels; a failed check or a conflicting update drops it with a comment on the ticket); or 409 saying what you must fix: `run #<id> (<name>) failed on this pull request's head; fix it or re-run it before merging`, `conflicts in <files>` (resolve them on the branch by hand), or your rights. `POST {r}/pulls/{n}/update` `{}` still updates a branch by itself (the new head's `sha`, or 409 `conflicts in <files>` with nothing changed); a merge needs no call to it. `DELETE {r}/branches/{branch}`.
- Releases: `POST {r}/releases/next` `{ "action": "now"|"hold"|"resume" }` (writers; `ship.md`, The release).
- A private repository's download key: `{r}/releases/key` (`GET` for writers and its jobs, `POST` a new one, `DELETE`; owner or admin). `…/releases/download/<tag>/<file>?key=<key>` then needs no sign-in, and the key opens nothing else. Make one only when the user asks.
- Actions: `POST {r}/actions/workflows/{file}/dispatches` `{ "ref", "inputs" }` returns the run's `id` (as `{ "id", "following": true }` where that workflow is already queued or running on the same ref with the same inputs: that run's `id`, nothing new started); `POST {r}/actions/runs/{id}/cancel` or `/rerun`; `DELETE {r}/actions/runs/{id}` (a finished run); `POST {r}/actions/runs/delete` clears finished runs (`ids`, or `before` ms, `status`, `workflow`; `git_read` `GET` with that query counts them first).
- Wiki: `POST {r}/wiki/new` and `PATCH {r}/wiki/page/{name}` with `title` and `content_base64`.
- The repository (its owner or an admin): `PATCH {r}` `{ "name" }` renames it, `POST {r}/transfer` `{ "new_owner" }` moves it to another owner; each answers it under its new `full_name`. Admins: `DELETE /admin/users/{name}`.

`git_read` and `git` answer `status` (the HTTP status) and `json`: what the forge refuses (403, 404, 409, 422) is a `status` with `json.message`, and the tool call itself does not fail. Writes need write access. Assign others, or close a ticket by hand, only as the user asks.

A connector may hold only some of the git scopes; reads need none. A `git` write needs `git:issues` (tickets, comments), `git:code` (pull requests and merges, branches, tags, the wiki; also a push), `git:release` (actions, releases) or `git:admin` (everything else: repository settings, actions secrets, push mirrors, `git_server`). Without it the call answers `forbidden` (`git needs git:release, not in this connector's scopes`), final for that grant: say what is missing in the report, do not work around it.

## Tickets

A ticket is the unit of work (`ship.md`). Not started, it has no branch and the API calls it an issue (`{r}/issues`); started, it has its branch on the same number and the API calls it a pull request (`{r}/pulls`).

- `git_read` `{r}/lanes` (one repository) or `/user/lanes` (every one you are a member of): `open` (not started), `doing` (in progress) and `done` (merged and closed in the last 24 hours; older ones leave the board, still readable by number), each card `repo`, `number`, `title`, `plan` (true: not started), `state`, `merged`, `branch`, `checks`, `behind_by`, `conflict`, `ready` (a merge goes through now), `waits` (why not), `merge_queued` (`{ requester, at }`: a merge asked waits for its checks) and `released` (the tag that carried a merge, "" until one does).
- `POST {r}/issues/{n}/move` `{ "to": "doing" | "done" | "open", "branch" }`, writers: `doing` starts a ticket (its branch, from the default branch's tip, `branch` or `feat/` and its title's first words; one already pushed is taken), `done` merges one in progress as `merge` does (202 when it waits and the forge merges it later, 409 says what to fix) or closes one not started, `open` reopens a closed one that never merged, or hands one in progress back to Open while its branch has no commits of its own (the branch deleted). Starting adds the starter to its assignees.
- One in progress carries `overlaps` (others into the same base changing the same files: `number`, `title`, `branch`, `user`, `files`).
- `POST {r}/issues` `{ "title", "body", "assignees", "holds_release" }` files one not started, only when the user asks, a plan included (`ship.md`, Plans are tickets): the title plain, the body plain sentences or, for a plan, markdown. `PATCH {r}/issues/{n}` `{ "title", "body", "assignees", "state", "holds_release" }`. `DELETE {r}/issues/{n}` removes one not started for good (the repository's owner or an admin), only when the user asks.
- A plan's parts are its description's task items (`- [ ] part`); `parts` on a ticket and its card gives each one's state (`done`, `doing`, `todo`). A plan is started and merged as one ticket on one branch: tick a part by editing the description. Merging while some parts are done or in progress and others aren't merges a stage (into the base and the next release, the ticket open, its branch kept; 409 "nothing to merge" with nothing new since); the merge after the last part is ticked closes it and deletes the branch. With every part still to do the merge closes the ticket: task items are only for work still to be merged, so what is left to check after the release goes in as a plain bullet.
- Comments work on both: `POST {r}/issues/{n}/comments` `{ "body" }`. Keep them short and for people (`ship.md`, Talk on the ticket).

## Working copy

Branches are `<kind>/<topic>`: kind one of `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`; topic two to six lowercase hyphenated words saying what changes (`fix/update-feed-empty-installers`). Never a session, tool or agent prefix (`claude/`), nor a random or numbered suffix; a branch the user names follows the same rule.

- Before any work, every time: `git fetch origin --prune`. A new branch starts from origin's tip: `git checkout -B <default> origin/<default> && git checkout -b <branch>`. A branch already in progress takes it in before more work: `git merge origin/<default>` (resolve, run the checks). Never start from a local default branch or an old branch without fetching first.
- A checkout whose `origin` is on the mesh's domain or `git.<domain>`: where `git config user.name` and `user.email` aren't `<user>` and `<user>@git.<domain>`, set them in that repository only.
- No checkout here: clone `https://<domain>/{owner}/{repo}.git` where you run, or on a mesh host with `terminal_run` `git: true` (git signs in as the user there).
- Push with `git push -u origin <branch>`; git signs in with the user's own saved login. Never ask for, type or store a password, key or token; a push answering 401 or 403 means this machine has no login for the mesh's domain: tell the user. Never force push; never delete an unmerged branch unless asked.

Checks, tickets in progress, merging and the release follow `ship.md`, whether the ticket was started from the lanes or opened from a branch.

## Administration

- Push mirrors (a repository pushed to GitHub, GitLab, Codeberg or another forge): `git_read` `{r}/push_mirrors` lists each with its last push (`status.ok`, `status.log`). Only when the user asks: `git` `POST {r}/push_mirrors/sync` pushes all now, `{r}/push_mirrors/{name}/sync` one, returning each result; `POST`/`PATCH {r}/push_mirrors` adds or changes one with the details the user gives. Tokens are never returned.
- Actions: workflows in `.phosphorus/workflows/` or `.github/workflows/` run on hosts enabled as runners (Settings › git forge, `/settings/git`, who hosts what). A run stuck in `queued` means no runner matches its `runs-on`.
- `git_server`, only when the user asks: with no arguments, the hosts with a copy of the git database (`dbs`: up, order, `lead`), the site, the runners and `storage` (each copy and runner host's `appdata/git` by part, and `unused`: what the hourly sweep frees; never measure it with `du` or sqlite over `terminal_run`). Writes go to every copy and the most current one leads. `db` with `on` adds or removes a copy (not the last); `site` serves or releases the `git.<domain>` alias (the domain's root serves the repositories either way); `runner` with `on` enables a runner; `large_files` with `dir` keeps a copy's release files and LFS objects in a folder on another disk of that host (a whole path, its parent there already, the folder new or empty), an empty `dir` takes them back.
- Forge users: `git_read` `/admin/users` lists them (admin, active, created, repositories owned); `git` `DELETE /admin/users/{name}` removes one gone from the mesh who owns no repositories, only when the user asks (409 with the reason otherwise); `git` `PUT /admin/users/{name}/emails` `{ "emails": [...] }` sets the other emails their commits were made with, so those commits show as theirs (picture and link).
