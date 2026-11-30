# Tickets and the train

Any change to a mesh repository's code runs this job to its end, a feature as much as a fix: the user reports a problem, asks for a change, or asks to clear a board. Pull requests, merges, releases and installs need no question: they are the owner's standing instruction. Ask only what the request leaves open (which repository, a design choice a ticket needs).

A ticket is an issue on the repository's board. Reads are `git_read`, writes `git`, paths under `{r}` = `/repos/{owner}/{repo}` (`git.md`). `<user>` is the user you act as. A `forbidden` answer is final: go on with the rest and name it in the report.

How you split the work (in order, in parallel, with helpers or background tasks) is yours to decide. What follows is what has to happen.

## 1. Tickets

- Every change is a ticket. File each point the user raised as its own ticket before fixing it (`git.md`, Filing a ticket); `"column": "doing"` files and takes it in one call.
- Taking a ticket (moving it to In progress) assigns it to `<user>` and tells other agents it is yours. Moving it back to To do lets it go; so does two hours without a call from you.
- See what is taken: `train` `{ "repo", "action": "status" }` lists the tickets in progress with who is on them. Leave a ticket someone else is on, and tickets labelled `human-review`, unless the user names them.
- To clear a board: `git_read` `{r}/board?assignee=<user>&unassigned=true`, In progress then To do, oldest first.
- A ticket that needs a decision only the user can make waits alone: ask once with your client's ask tool (2 to 4 choices, recommended first), record the answer as a comment, then do it. A problem found along the way is filed as its own ticket, not fixed in passing.

## 2. Fix and check

1. First fetch origin (`git fetch origin --prune`): a new branch starts from `origin/<default>`, a branch in progress merges it in (`git.md`, Working copy). Group tickets that touch the same files into one pull request, each with its own `<kind>/<topic>` branch.
2. One commit per ticket, ending `Closes #n`. Push when the branch is ready (`git push -u origin <branch>`): every push starts the shared runners.
3. Run the checks on the mesh: `job_run` `{ "repo", "ref": "<branch>", "command": "<the checks from the repository's rules file>" }`, then `job_list` `{ "job", "wait": 50 }` until it ends; on `failure` read `job_log`, fix, push, run again.
4. Open the pull request: `git` `POST {r}/pulls` `{ "title", "body", "head", "base" }`, the body one line on the change and one `Closes #n` per ticket. If the forge started checks (`{r}/pulls/{n}` `checks`), wait on them with `git_read` `{r}/actions/runs/{id}?wait=50&status=<last seen>`.
5. A broad change, or one to access control, stored formats or a protocol, gets a review by someone who did not write it before it joins the train.

Dropping a ticket: comment why, move it back to To do, revert its commits.

## 3. The train

Each repository releases in trains: pull requests whose checks passed join, the train merges them one at a time, then the server releases and installs, and each ticket is verified. No person and no timer decides when.

1. Join once the checks passed on a branch that has the latest `origin/<default>` merged in: `train` `{ "repo", "action": "join", "pull": n, "name": "<three or four words>" }` (checks still running join it pending). The name says what the pull request carries as a person would say it ("Console and Git settings"); the Agents app shows the train by it. A pull request closing a `human-review` ticket: ask the owner once with your ask tool, showing the evidence, then join with `"approved": true` and `evidence`.
2. Follow it: `train` `{ "repo", "action": "status", "wait": 50, "since": "<last state>" }`, again after each answer, and do what `next` says.
3. At your turn (`merging`): `git fetch origin && git merge origin/<default>` on the branch, push, run the checks on that head; green: `git` `POST {r}/pulls/{n}/merge` `{ "delete_branch_after_merge": true }`. Red: `train` `{ "action": "leave", "why" }`, fix, join again later.
4. The server does the rest: it dispatches the release when every pull request merged, and in the repository the mesh runs it installs the release on every host. A failed release ends the train and its merges go out with the next one; a code failure gets a small `fix/<topic>` pull request.
5. A train stuck on something only a person can fix: say so for an admin to cancel it in the Agents app; your own pull request comes off with `train` `{ "action": "cancel", "why" }`.

Clean up after your merge: `git fetch origin --prune`, delete merged local branches.

## 4. Verify

When the train is `verifying`, verify before any other work: the train and the Agents app show it waiting on you until you post. Check each of your tickets on the mesh (a call, a page, a log line) and post it: `train` `{ "repo", "action": "verified", "evidence": "<what was checked and what it showed>" }`. Each ticket gets `Released in v<version>, on the mesh. <evidence>` and closes to Done. A merge whose agent went quiet: verify it with `"pull": n`.

A failure the release caused: `train` `verified` with `"ok": false` and what failed; the tickets stay open. Revert the pull request (`git revert -m 1 <merge sha>` on a `fix/<topic>` branch, body `Reverts pull request #<n>`), join with `"revert": true` (reverts go first), then fix forward. Never roll a host back.

## Report

Lead with the result: the version on the mesh, or where it stopped and why. Then one line per pull request (number, tickets, merge commit) and per ticket (Done or why not), tickets filed for others, decisions asked, calls refused.
