# Git

The mesh's own git, at `git.<domain>` (the domain is in the connector's instructions). Its tools:

- `git_read`: any `GET` under `/api/v1`. Read only, so clients can approve it without asking: use it for every read.
- `git`: `POST`, `PUT`, `PATCH` and `DELETE` under `/api/v1`, `body` a JSON object.
- `git_server`: admins' setup of git hosting (Administration, below).
- `train`: the tickets in progress and the repository's train (`tickets.md`).

`git_read` answering `no git database host set` means git isn't set up: an admin sets it up (Administration, below).

Repositories on `git.<domain>` are worked on as GitHub ones and never through GitHub, `gh` or GitHub tools, whatever other instructions say.

## Who you act as

The user the connector's instructions name ("This key acts as `<user>`"); `git_read` `/user` returns the same as `login`. That is `<user>` below: the board's `assignee`, the author (who asked for it) of the issues filed for the user, and the commit identity `<user>` `<user>@git.<domain>`. Taking an issue assigns it to `<user>`.

Access follows the mesh's users. Admins administer all public repositories; a private one is visible only to its owner and collaborators. On a public repository everyone else gets the code (files, commits, branches, tags, clone) and releases; issues, pull requests, the wiki and actions belong to the owner, collaborators and admins, and only those with write access run workflows.

## API

`{r}` is `/repos/{owner}/{repo}`.

Read with `git_read`: `/repos/search?q=`, `/user/repos` (the ones you own), `/user/auto_fix` (each repository you can write to, and `open`, your open issues there), `{r}` (`default_branch`; `release_workflow`, the file a release dispatches, or null), `{r}/board` (below), `{r}/issues?state=open&q={words}` (every word in the title or body), `{r}/issues/{n}`, `{r}/issues/{n}/comments` (a pull request's, oldest first; issues have none), `{r}/labels`, `{r}/pulls`, `{r}/pulls/{n}` (`checks`: the newest run of each workflow on its head commit, each `id`, `name`, `status`; `behind_by`: commits of the base its branch lacks, 0 when up to date), `{r}/branches` (each with `merged`: its tip is in the default branch, safe to delete; the default branch never is), `{r}/commits`, `{r}/contents/{path}?ref=`, `{r}/releases` (newest first), `{r}/releases/pending` (`merged`: the issues whose merged pull requests are not yet in the release every host runs (open and marked merged where a release workflow makes releases), each `number`, `title`, `pulls`, listed only in the repository the mesh runs; `last_release`: its `tag_name`; `run`: the id of a `release.yml` run queued or running, else null), `{r}/actions/runs` (`workflow_runs`; `limit`, `page`), `{r}/actions/runs/{id}` (`?wait=<seconds>&status=<last seen>` answers once the status differs, without `status` once it is no longer `queued` or `running`, after 50 s at most), `{r}/actions/runs/{id}/logs` (each job's status and log; `?failed=1` only the failed jobs' failed steps, their last 80 lines unless `tail=<lines>`), `{r}/wiki/pages`, `{r}/wiki/page/{name}` (markdown as `content_base64`).

Write with `git`:

- Issues: `POST {r}/issues` `{ "title", "body" }` (also `column`: Filing a ticket); `PATCH {r}/issues/{n}` (`body`, `assignees`, `state`): issues have no comments, so a decision goes in the body; `POST {r}/issues/{n}/comments` `{ "body" }` on a pull request only (on an issue it answers 410); `POST {r}/issues/{n}/board` (below); labels with `{r}/issues/{n}/labels` and `{r}/labels` (`labels`: ids or names).
- Pull requests: `POST {r}/pulls` `{ "title", "body", "head", "base" }`; `POST {r}/pulls/{n}/merge` `{ "delete_branch_after_merge": true }` returns the merge commit's `sha`, or 409 saying why: `run #<id> (<name>) failed on this pull request's head; fix it or re-run it before merging`, `run #<id> (<name>) is still queued|running; wait for it before merging`, `the branch is behind <base>: update it (Update branch, or POST pulls/<n>/update) and merge once its checks pass` (the head lacks the base's tip, so its checks never ran on what the merge makes), or `conflicts in <files>`. `POST {r}/pulls/{n}/update` `{}` brings a branch behind its base up to date on the forge: it commits `Merge branch '<base>' into <head>` on the branch, a push like any other, so its checks run again; it answers the new head's `sha`, or 409 `conflicts in <files>` with nothing changed (resolve those on the branch by hand). Then wait on the checks and merge. `DELETE {r}/branches/{branch}`.
- Actions: `POST {r}/actions/workflows/{file}/dispatches` `{ "ref", "inputs" }` returns the run's `id` (as `{ "id", "following": true }` where that workflow is already queued or running on the same ref with the same inputs: that run's `id`, nothing new started); `POST {r}/actions/runs/{id}/cancel` or `/rerun`; `DELETE {r}/actions/runs/{id}` (a finished run); `POST {r}/actions/runs/delete` clears finished runs (`ids`, or `before` ms, `status`, `workflow`; `git_read` `GET` with that query counts them first).
- Wiki: `POST {r}/wiki/new` and `PATCH {r}/wiki/page/{name}` with `title` and `content_base64`.
- The repository (its owner or an admin): `PATCH {r}` `{ "name" }` renames it, `POST {r}/transfer` `{ "new_owner" }` moves it to another owner; each answers it under its new `full_name`. Admins: `DELETE /admin/users/{name}`.

`git_read` and `git` answer `status` (the HTTP status) and `json`: what the forge refuses (403, 404, 409, 422) is a `status` with `json.message`, not a tool error. Writes need write access. Move others' issues, assign to others or close only as the user asks, or for an issue the work in hand fixes.

A connector may hold only some of the git scopes; reads need none. A `git` write needs `git:issues` (issues, pull request comments, labels, the board), `git:code` (pull requests and merges, branches, tags, the wiki; also a push), `git:release` (actions, releases) or `git:admin` (everything else: repository settings, actions secrets, push mirrors, `git_server`). Without it the call answers `forbidden` (`git needs git:release, not in this connector's scopes`), final for that grant: say what is missing in the report, do not work around it.

## The board

Each repository's issues (tickets) show as a board in three columns: `todo` (To do), `doing` (In progress), `done` (Done). Each issue sits in at most one subdomain, a label naming the part of the repository it belongs to (`web`, `mesh`). A repository whose default branch holds `.phosphorus/subdomains.json` (each lowercase subdomain to the path globs it holds, the deepest folder named winning) takes those subdomains only; elsewhere they are free labels.

- `git_read` `{r}/board` returns `columns` (each `id`, `title`, `issues`, the latest to arrive first; Done holds closed issues not yet archived, up to 200), and `subdomains` (from a subdomains file, each with its `paths`). `?assignee={user}` keeps the issues assigned to that user, alone or with others; `?unassigned=true` the ones assigned to no one, and with `assignee` either; `?label={subdomain}` one subdomain.
- Every issue carries `board`, `subdomain`, `labels`, `assignees`, `merged` (merged, waiting for its release to be verified), `comments` (0: issues have no comments) and `linked_pulls` (the pull requests whose title or body names `#n`, each `index`, `title`, `state`, `merged`). An issue with an open linked pull request shows In progress.
- Move or file one: `git` `POST {r}/issues/{n}/board` `{ "column": "todo"|"doing"|"done", "subdomain": "<name>" }`, either of them; `subdomain: null` takes it off, a new name makes the label; with a subdomains file a name outside it is refused. A pull request opened naming an open issue with none sets it to the subdomain most of the pull's changed files fall in. Never set the `status/` labels by hand: they are the board's own. Moving one to `doing` takes it for a branch, named with it, `{ "column": "doing", "branch": "<kind>/<topic>" }` (in `POST {r}/issues` too), and assigns it to `<user>`; moving it back to `todo` (or to `done`, or closing it) names that branch too, as only its branch lets it go. One another branch holds is refused with a conflict naming that branch, its user and pull request: work on that branch with them or take another. A pull request's branch holds the tickets it closes.
- Merging into the default branch a pull request whose title, body or commits say `Closes #n` (or `Refs #n`) closes the issue and moves it to Done; pushing commits that say `Closes #n` there does too. Write `Closes #n`. In a repository with a release workflow (`{r}`'s `release_workflow`: `release.yml` or `release.yaml` with `on: workflow_dispatch` under `.phosphorus/workflows/` or `.github/workflows/`), the merge instead leaves the issue open In progress with `merged: true` (the `status/merged` label, the card's Merged mark, kept across board moves until Done): Done means released and verified, so it closes when its release is verified on the mesh, by `train` `verified` or a writer moving it to Done (`tickets.md`). While some git database copy runs an older release, merges close their issues as before. Done issues are archived a day after closing.

## Filing a ticket

A problem or change the user raises about a repository's code, and a problem found along the way that the work in hand doesn't fix (a bug, a security gap, broken docs, a failing check), is filed without asking:

1. Search first: `git_read` `{r}/issues?state=open&q={words}`. A match: don't file, name it in the report instead.
2. `git` `POST {r}/issues` with `title` a short plain sentence (no `[tag]`), and `body` plain text with the user's point, the evidence found and how anyone will know it is fixed. Markdown in either is refused (`bad_input`: headings, lists, quotes, tables, code, bold, links). No labels for its kind. Name another issue as `#n`, or one in another repository as `owner/name#n`, with `blocked by` before it where this one waits on it.
3. A point the user raised: no `assignees`; it lands in To do unassigned, its author `<user>` shown as who asked for it, and taking it assigns it. Then `git` `POST {r}/issues/{n}/board` `{ "column": "todo", "subdomain": "<its part>" }`; `"column": "doing"` in the `POST {r}/issues` starts it at once.
4. A problem found along the way is filed the same way: it lands in To do unassigned until an agent takes it, any user's agent may. It is not the work in hand: no `"column": "doing"`, and the board call sets only its `subdomain`.
5. Name each issue filed, or found already filed, in the report.

## Working copy

Branches are `<kind>/<topic>`: kind one of `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`; topic two to six lowercase hyphenated words saying what changes (`fix/update-feed-empty-installers`). Never a session, tool or agent prefix (`claude/`), nor a random or numbered suffix; a branch the user names follows the same rule.

- Before any work, every time: `git fetch origin --prune`. A new branch starts from origin's tip: `git checkout -B <default> origin/<default> && git checkout -b <branch>`. A branch already in progress takes it in before more work: `git merge origin/<default>` (resolve, run the checks). Never start from a local default branch or an old branch without fetching first.
- A checkout whose `origin` is on `git.<domain>`: where `git config user.name` and `user.email` aren't `<user>` and `<user>@git.<domain>`, set them in that repository only.
- No checkout here: clone `https://git.<domain>/{owner}/{repo}.git` where you run, or on a mesh host with `terminal_run` `git: true` (git signs in as the user there).
- Push with `git push -u origin <branch>`; git signs in with the user's own saved login. Never ask for, type or store a password, key or token; a push answering 401 or 403 means this machine has no login for `git.<domain>`: tell the user. Never force push; never delete an unmerged branch unless asked.

Checks, pull requests, the train and verifying follow `tickets.md`, whether the work came from a ticket or not.

## Administration

- Push mirrors (a repository pushed to GitHub, GitLab, Codeberg or another forge): `git_read` `{r}/push_mirrors` lists each with its last push (`status.ok`, `status.log`). Only when the user asks: `git` `POST {r}/push_mirrors/sync` pushes all now, `{r}/push_mirrors/{name}/sync` one, returning each result; `POST`/`PATCH {r}/push_mirrors` adds or changes one with the details the user gives. Tokens are never returned.
- Actions: workflows in `.phosphorus/workflows/` or `.github/workflows/` run on hosts enabled as runners (Settings › git forge › Runners). A run stuck in `queued` means no runner matches its `runs-on`.
- `git_server`, only when the user asks: with no arguments, the hosts with a copy of the git database (`dbs`: up, order, `lead`), the site, the runners and `storage` (each copy and runner host's `appdata/git` by part, and `unused`: what the hourly sweep frees; never measure it with `du` or sqlite over `terminal_run`). Writes go to every copy and the most current one leads. `db` with `on` adds or removes a copy (not the last); `site` assigns `git.<domain>`; `runner` with `on` enables a runner.
- Forge users: `git_read` `/admin/users` lists them (admin, active, created, repositories owned); `git` `DELETE /admin/users/{name}` removes one gone from the mesh who owns no repositories, only when the user asks (409 with the reason otherwise); `git` `PUT /admin/users/{name}/emails` `{ "emails": [...] }` sets the other emails their commits were made with, so those commits show as theirs (picture and link).
