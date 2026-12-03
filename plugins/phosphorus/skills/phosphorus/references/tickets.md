# Tickets and the train

Any change to a mesh repository's code runs this job to its end, from before the first edit, a feature as much as a fix, whether or not the request named the mesh (a checkout whose origin is on `git.<domain>` is one): the user reports a problem, asks for a change, or asks to clear a board. Commits, pushes, pull requests, train joins, merges, releases and installs need no question (SKILL.md, Ship what you change). Ask only what the request leaves open (which repository, a design choice a ticket needs).

A ticket is an issue on the repository's board. Reads are `git_read`, writes `git`, paths under `{r}` = `/repos/{owner}/{repo}` (`git.md`). `<user>` is the user you act as. A `forbidden` answer is final: go on with the rest and name it in the report.

How you split the work (in order, in parallel, with helpers or background tasks) is yours to decide. What follows is what has to happen.

## 1. Tickets

- Every change is a ticket. File each point the user raised as its own ticket before fixing it (`git.md`, Filing a ticket); `"column": "doing", "branch": "<kind>/<topic>"` files and takes it in one call.
- A ticket is held by the branch you work on it in. Take it with `git` `POST {r}/issues/{n}/board` `{ "column": "doing", "branch": "<kind>/<topic>" }`: it is assigned to `<user>` and held for that branch; a take naming no branch is refused. One another branch holds is refused with a conflict naming that branch, its user and pull request: work with them on that branch (take it again with their branch and push to it) or pick another ticket. Moving it back to To do lets it go; only its branch does: a move to To do or Done, or a close, of a ticket a branch holds names that branch (`"branch"` in the body), else it is refused. A branch keeps its tickets while it is heard from (pushes to it, git calls naming it, train calls of its pull request, train status while it is on a train); two hours without a word, a day once it has a pull request, and they go back to To do.
- See what is taken: `train` `{ "repo", "action": "status", "detail": true }` lists the tickets in progress with the branch, pull request and user holding each. Leave a ticket someone else is on, and tickets labelled `human-review`, unless the user names them.
- To clear a board: `git_read` `{r}/board?assignee=<user>&unassigned=true`, In progress then To do, oldest first.
- A ticket that needs a decision only the user can make waits alone: ask once with your client's ask tool (2 to 4 choices, recommended first), record the answer in the issue body (`PATCH {r}/issues/{n}` `{ "body" }`; issues have no comments), then do it. A problem found along the way is filed as its own ticket, not fixed in passing.

## 2. Fix and check

1. First fetch origin (`git fetch origin --prune`): a new branch starts from `origin/<default>`, a branch in progress merges it in (`git.md`, Working copy). Group tickets that touch the same files into one pull request, each with its own `<kind>/<topic>` branch.
2. One commit per ticket, ending `Closes #n`. Push when the branch is ready (`git push -u origin <branch>`): every push starts the shared runners.
3. Run the checks from the repository's rules file where you work, in your own checkout: install a missing tool there rather than running anything on a mesh host. On a failure fix, commit and run them again before pushing.
4. Open the pull request: `git` `POST {r}/pulls` `{ "title", "body", "head", "base" }`, the body one line on the change and one `Closes #n` per ticket. If the forge started checks (`{r}/pulls/{n}` `checks`), wait on them with `git_read` `{r}/actions/runs/{id}?wait=50&status=<last seen>`.
5. A broad change, or one to access control, stored formats or a protocol, gets a review by someone who did not write it before it joins the train.

Dropping a ticket: move it back to To do with the branch, revert its commits.

## 3. The train

A repository with a release workflow (`{r}`'s `release_workflow` not null) rides a release train by default: the train merges, releases, installs, fixes and verifies without anyone driving it. The first time you work in one, look in its `CLAUDE.md` (at the root of the default branch) for a `Release train:` line. None: ask the user once with your ask tool, "Would you like to create a release train for <repo>? It merges, releases, updates the mesh and checks each ticket automatically" (Yes, recommended; No), and add the answer to that `CLAUDE.md` as `Release train: yes` or `Release train: no`, committed with your first ticket. `no`: open and merge pull requests as `git.md` says, without joining a train. A repository without a release workflow has no train.

Each repository releases in trains of many tickets together. A ticket rides the repository's forming train from when you take it; join its pull request when it is ready, and the train leaves with its tickets together: as soon as every ticket held in the repository is ready. Else, 30 minutes after its first ticket was ready, it leaves with the ready ones (at least four of them, or once that first one is 45 minutes old) and the rest go on the next train, as do those past sixteen, ready ones taking the seats first (`train` `status` `step` says what the forming train waits on). A pull request ready while a train merges boards it. The train merges its pull requests one at a time, then the server releases and installs, and each ticket is verified. Only merging and releasing are one at a time: the next train departs and merges while the one before it releases, installs and verifies, and its own release waits until that install is done (one at a time while a host runs an older release), so a repository can have two trains under way (`status` shows yours as `train` and, with `"detail": true`, the others as `others` and the forming one as `then`). Nothing of yours on the forming train: take an unassigned To do ticket (`git_read` `{r}/board?unassigned=true`) so it rides.

1. Join once the checks passed on a branch that has the latest `origin/<default>` merged in (with pull request checks, step 3, the forge's on the merged head are enough): `train` `{ "repo", "action": "join", "pull": n, "name": "<at most eight words>" }` (checks still running join it pending). The name says what the pull request changes in at most eight plain words, as a person would say it ("Mesh graph spreads hosts on both sides of the hub"); the git app's Trains shows the train by it. A pull request closing a `human-review` ticket: ask the owner once with your ask tool, showing the evidence, then join with `"approved": true` and `evidence`.
2. Follow it: `train` `{ "repo", "action": "status", "wait": 50, "since": "<last state>" }`, again after each answer, and do what `next` says for each of your pull requests (they can be on different trains).
3. At your turn (`merging`): `git` `POST {r}/pulls/{n}/merge` `{ "delete_branch_after_merge": true }`. A repository with pull request checks (a `pull_request` workflow) runs them itself on the head merged with the default branch, again each time that branch moves, and the merge waits for them, so neither an update nor a local run: a 409 naming a run `on this pull request merged with` the base means wait on that run (`git_read` `{r}/actions/runs/{id}?wait=50`) and merge again; `no checks ran` or `has no run` means `POST {r}/pulls/{n}/update` starts them. Without them, a 409 for a branch behind `origin/<default>` means bring it up to date with `git` `POST {r}/pulls/{n}/update`, run the checks on that head, and merge once green. Either way a conflict is `git fetch origin && git merge origin/<default>` on the branch, resolve, push; a red check: `train` `{ "action": "leave", "pull": n, "why" }`, fix, join again later.
4. The server does the rest: it dispatches the release when every pull request merged, and in the repository the mesh runs it installs the release on every host. A failed release ends the train and its merges go out with the next one; a code failure gets a small `fix/<topic>` pull request.
5. A train stuck on something only a person can fix: say so for an admin to cancel it in the git app's Trains; your own pull request comes off with `train` `{ "action": "cancel", "pull": n, "why" }`. `leave`, `cancel` and `verified` take `pull`; without it they act on your only pull request there and ask for it when you have more.

Clean up after your merge: `git fetch origin --prune`, delete merged local branches.

## 4. Verify

When the train is `verifying`, verify before any other work: the train and the git app's Trains show it waiting on you until you post. Check each of your tickets on the mesh (a call, a page, a log line) and post it: `train` `{ "repo", "action": "verified", "pull": n, "evidence": "<what was checked and what it showed>" }`. The evidence is kept on your merge in the train (its member's `note`) and each ticket closes to Done, with no comment. Another user's merge whose branch went quiet: verify it with its `"pull"` too.

A failure the release caused: `train` `verified` with `"ok": false` and what failed; the tickets stay open. Revert the pull request (`git revert -m 1 <merge sha>` on a `fix/<topic>` branch, body `Reverts pull request #<n>`), join with `"revert": true` (it goes first on whichever train merges next, even one already merging), then fix forward. Never roll a host back.

## Report

Lead with the result: the version on the mesh, or where it stopped and why. Then one line per pull request (number, tickets, merge commit) and per ticket (Done or why not), tickets filed for others, decisions asked, calls refused.
