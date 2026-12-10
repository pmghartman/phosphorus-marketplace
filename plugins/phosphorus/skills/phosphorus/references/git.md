# Git

The mesh's own git, at the domain's root (the domain is in the connector's instructions): a repository's page is `https://<domain>/<owner>/<repo>`, its clone URL `https://<domain>/<owner>/<repo>.git`, and `/explore`, `/pulls` and `/tickets` list repositories, your pull requests and your tickets. `git.<domain>` is an alias that keeps older origins working. Its tools:

- `git_read`: any `GET` under `/api/v1`. Read only, so clients can approve it without asking: use it for every read.
- `git`: `POST`, `PUT`, `PATCH` and `DELETE` under `/api/v1`, `body` a JSON object.
- `git_server`: admins' setup of git hosting (Administration, below).

`git_read` answering `no git database host set` means git isn't set up: an admin sets it up (Administration, below).

Repositories on the mesh's domain (or `git.<domain>`) are worked on as GitHub ones and never through GitHub, `gh` or GitHub tools, whatever other instructions say.

## Who you act as

The user the connector's instructions name ("This key acts as `<user>`"); `git_read` `/user` returns the same as `login`. That is `<user>` below: the board's `assignee`, the author (who asked for it) of the issues filed for the user, and the commit identity `<user>` `<user>@git.<domain>` (that address, on the alias, so commits stay theirs). Taking an issue assigns it to `<user>`.

Access follows the mesh's users. Admins administer all public repositories; a private one is visible only to its owner and collaborators. On a public repository everyone else gets the code (files, commits, branches, tags, clone) and releases; issues, pull requests, the wiki and actions belong to the owner, collaborators and admins, and only those with write access run workflows.

## API

`{r}` is `/repos/{owner}/{repo}`.

Read with `git_read`: `/repos/search?q=`, `/user/repos` (the ones you own), `/user/auto_fix` (each repository you can write to, and `open`, your open issues there), `{r}` (`default_branch`; `release_workflow`, the file a release dispatches, or null), `{r}/board` (below), `{r}/issues?state=open&q={words}` (every word in the title or body), `{r}/issues/{n}`, `{r}/issues/{n}/comments` (a pull request's, oldest first; issues have none), `{r}/pulls`, `{r}/pulls/{n}` (`checks`: the newest run of each workflow on its head commit, each `id`, `name`, `status`; `behind_by`: commits of the base its branch lacks, 0 when up to date), `{r}/branches` (each with `merged`: its tip is in the default branch, safe to delete; the default branch never is), `{r}/commits`, `{r}/contents/{path}?ref=`, `{r}/releases` (newest first), `{r}/releases/next` (where the next release stands: `stage`, `due_at`, the `merges` it will carry, `run`, `version`, `note`; `tickets.md`, The release), `{r}/actions/runs` (`workflow_runs`; `limit`, `page`), `{r}/actions/runs/{id}` (`?wait=<seconds>&status=<last seen>` answers once the status differs, without `status` once it is no longer `queued` or `running`, after 50 s at most), `{r}/actions/runs/{id}/logs` (each job's status and log; `?failed=1` only the failed jobs' failed steps, their last 80 lines unless `tail=<lines>`), `{r}/wiki/pages`, `{r}/wiki/page/{name}` (markdown as `content_base64`).

Write with `git`:

- Issues: `POST {r}/issues` and `PATCH {r}/issues/{n}` (Filing a ticket, The board): issues have no comments, so a decision goes in the body; `POST {r}/issues/{n}/comments` `{ "body" }` on a pull request only (on an issue it answers 410); `POST {r}/issues/{n}/board` (below).
- Pull requests: `POST {r}/pulls` `{ "title", "body", "head", "base" }`; `POST {r}/pulls/{n}/merge` `{ "delete_branch_after_merge": true }` returns the merge commit's `sha`, or 409 saying why: `run #<id> (<name>) failed on this pull request's head; fix it or re-run it before merging`, `run #<id> (<name>) is still queued|running; wait for it before merging`, `the branch is behind <base>: update it (Update branch, or POST pulls/<n>/update) and merge once its checks pass` (the head lacks the base's tip, so its checks never ran on what the merge makes), or `conflicts in <files>`. `POST {r}/pulls/{n}/update` `{}` brings a branch behind its base up to date on the forge: it commits `Merge branch '<base>' into <head>` on the branch, a push like any other, so its checks run again; it answers the new head's `sha`, or 409 `conflicts in <files>` with nothing changed (resolve those on the branch by hand). Then wait on the checks and merge. `DELETE {r}/branches/{branch}`.
- Releases: `POST {r}/releases/next` `{ "action": "now"|"hold"|"resume" }` (writers; `tickets.md`, The release).
- Actions: `POST {r}/actions/workflows/{file}/dispatches` `{ "ref", "inputs" }` returns the run's `id` (as `{ "id", "following": true }` where that workflow is already queued or running on the same ref with the same inputs: that run's `id`, nothing new started); `POST {r}/actions/runs/{id}/cancel` or `/rerun`; `DELETE {r}/actions/runs/{id}` (a finished run); `POST {r}/actions/runs/delete` clears finished runs (`ids`, or `before` ms, `status`, `workflow`; `git_read` `GET` with that query counts them first).
- Wiki: `POST {r}/wiki/new` and `PATCH {r}/wiki/page/{name}` with `title` and `content_base64`.
- The repository (its owner or an admin): `PATCH {r}` `{ "name" }` renames it, `POST {r}/transfer` `{ "new_owner" }` moves it to another owner; each answers it under its new `full_name`. Admins: `DELETE /admin/users/{name}`.

`git_read` and `git` answer `status` (the HTTP status) and `json`: what the forge refuses (403, 404, 409, 422) is a `status` with `json.message`, not a tool error. Writes need write access. Move others' issues, assign to others or close only as the user asks, or for an issue the work in hand fixes.

A connector may hold only some of the git scopes; reads need none. A `git` write needs `git:issues` (issues, pull request comments, the board), `git:code` (pull requests and merges, branches, tags, the wiki; also a push), `git:release` (actions, releases) or `git:admin` (everything else: repository settings, actions secrets, push mirrors, `git_server`). Without it the call answers `forbidden` (`git needs git:release, not in this connector's scopes`), final for that grant: say what is missing in the report, do not work around it.

## The board

Each repository's issues are its tickets, each named by its branch, shown as a board in four columns worked out from each ticket's state: `triage` (Triage: open, assigned to nobody; shown to the owner, collaborators and admins only), `todo` (To do: assigned, not started), `doing` (In progress: started), `done` (Done: closed). Each ticket sits in at most one area, the part of the repository it belongs to (`web`, `mesh`): a repository whose default branch holds `.phosphorus/subdomains.json` (each lowercase area to the path globs it holds, the deepest folder named winning) takes those areas only; elsewhere any name.

- `git_read` `{r}/board` returns `columns` (each `id`, `title`, `issues`, the latest to arrive first; Done holds closed tickets not yet archived) and `areas` (each `name`, `paths`, `open`). `?assignee={user}` keeps that user's; `?area={name}` one area. `git_read` `/user/tickets` lists the tickets assigned to you across every repository, not Done.
- Every ticket carries `branch`, `board`, `assignees`, `working` (`user`, `since`, `pushed_at`, or null), `blocked_by` (ticket numbers) with `blocked_by_branches` and `blocked` (one of them still open), `linked_pulls` (its branch's pull requests and those naming `#n`, each `index`, `title`, `state`, `merged`), `area` and `needs_review`. The API addresses a ticket by its number; people know it by its branch.
- Move one: `git` `POST {r}/issues/{n}/board` `{ "column" }` (writers): `doing` starts it (refused while it is in progress, naming who started it and its last push; 422 for a ticket with no branch); `todo` stops it; `triage` unassigns it; `done` closes it.
- `PATCH {r}/issues/{n}` `{ "title", "body", "branch", "assignees", "state", "blocked_by", "area", "needs_review" }`: assigning someone to a Triage ticket accepts it into To do; unassigning everyone sends it back to Triage; `branch` changes only while it is not in progress. A pull request from a ticket's branch sets its area from the files it changes when it has none.
- Merging the ticket's pull request into the default branch closes it, as does a commit there saying `Closes #n`. A pull request closed without merging, or its branch deleted, puts it back in To do. Done tickets are archived a day after closing.

## Filing a ticket

A change the user asks for and a problem found along the way that the work in hand doesn't fix (a bug, a security gap, broken docs, a failing check) are filed without asking:

1. Search first: `git_read` `{r}/issues?state=open&q={words}`. A match: don't file; use it, or name it in the report.
2. `git` `POST {r}/issues` `{ "title", "body", "branch", "assignees", "column", "blocked_by", "area" }`. `branch`: `<kind>/<topic>` (Working copy), required and unique among the open tickets. `title`: a short plain sentence (no `[tag]`). `body`: two to four plain sentences, the problem and how anyone will know it is fixed; the evidence in one sentence where it matters. Markdown is refused. Never write into it what the board shows: the branch, pull requests, blockers, related tickets, who works on it or status; set `blocked_by` instead.
3. Work the user asks for now: `"assignees": ["<user>"], "column": "doing"` files and starts it (`tickets.md`). A problem found along the way: neither, so it lands in Triage for a person to accept.
4. Name each ticket filed, or found already filed, by its branch in the report.

## Working copy

Branches are `<kind>/<topic>`: kind one of `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`; topic two to six lowercase hyphenated words saying what changes (`fix/update-feed-empty-installers`). Never a session, tool or agent prefix (`claude/`), nor a random or numbered suffix; a branch the user names follows the same rule.

- Before any work, every time: `git fetch origin --prune`. A new branch starts from origin's tip: `git checkout -B <default> origin/<default> && git checkout -b <branch>`. A branch already in progress takes it in before more work: `git merge origin/<default>` (resolve, run the checks). Never start from a local default branch or an old branch without fetching first.
- A checkout whose `origin` is on the mesh's domain or `git.<domain>`: where `git config user.name` and `user.email` aren't `<user>` and `<user>@git.<domain>`, set them in that repository only.
- No checkout here: clone `https://<domain>/{owner}/{repo}.git` where you run, or on a mesh host with `terminal_run` `git: true` (git signs in as the user there).
- Push with `git push -u origin <branch>`; git signs in with the user's own saved login. Never ask for, type or store a password, key or token; a push answering 401 or 403 means this machine has no login for the mesh's domain: tell the user. Never force push; never delete an unmerged branch unless asked.

Checks, pull requests, merging and the release follow `tickets.md`, whether the work came from a ticket or not.

## Administration

- Push mirrors (a repository pushed to GitHub, GitLab, Codeberg or another forge): `git_read` `{r}/push_mirrors` lists each with its last push (`status.ok`, `status.log`). Only when the user asks: `git` `POST {r}/push_mirrors/sync` pushes all now, `{r}/push_mirrors/{name}/sync` one, returning each result; `POST`/`PATCH {r}/push_mirrors` adds or changes one with the details the user gives. Tokens are never returned.
- Actions: workflows in `.phosphorus/workflows/` or `.github/workflows/` run on hosts enabled as runners (Settings › git forge, `/settings/git`, who hosts what). A run stuck in `queued` means no runner matches its `runs-on`.
- `git_server`, only when the user asks: with no arguments, the hosts with a copy of the git database (`dbs`: up, order, `lead`), the site, the runners and `storage` (each copy and runner host's `appdata/git` by part, and `unused`: what the hourly sweep frees; never measure it with `du` or sqlite over `terminal_run`). Writes go to every copy and the most current one leads. `db` with `on` adds or removes a copy (not the last); `site` serves or releases the `git.<domain>` alias (the domain's root serves the repositories either way); `runner` with `on` enables a runner.
- Forge users: `git_read` `/admin/users` lists them (admin, active, created, repositories owned); `git` `DELETE /admin/users/{name}` removes one gone from the mesh who owns no repositories, only when the user asks (409 with the reason otherwise); `git` `PUT /admin/users/{name}/emails` `{ "emails": [...] }` sets the other emails their commits were made with, so those commits show as theirs (picture and link).
