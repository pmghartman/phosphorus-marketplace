# Shipping a change

Any change to a mesh repository's code runs this job to its end, a feature as much as a fix, whether or not the request named the mesh (a checkout whose origin is on the mesh's domain or `git.<domain>` is one). Commits, pushes, pull requests and merges need no question (SKILL.md, Ship what you change). Ask only what the request leaves open (which repository, a design choice).

Reads are `git_read`, writes `git`, paths under `{r}` = `/repos/{owner}/{repo}` (`git.md`). `<user>` is the user you act as. A `forbidden` answer is final: go on with the rest and name it in the report.

The path is: branch, checks, pull request, merge. The release follows on its own.

## 1. Tickets

A ticket is one piece of work, named by its branch (`<kind>/<topic>`): the branch it is done on and the pull request from that branch are the same thing, and the board shows them together (`git.md`, The board). One branch, one ticket. Its column follows from its state, never set by hand:

- Triage: open, assigned to nobody. A problem caught, nobody's yet.
- To do: assigned to a person. Their agents may work on it.
- In progress: started. Nobody else starts it.
- Done: closed, by its pull request's merge or by hand.

The flow:

1. Find the work. Work the user asks for now: search for an open ticket that covers it (`git_read` `{r}/issues?state=open&q={words}`); none, file it assigned to `<user>` and started in one call (`git` `POST {r}/issues` `{ "title", "body", "branch": "<kind>/<topic>", "assignees": ["<user>"], "column": "doing" }`). Asked to clear your tickets: `git_read` `/user/tickets`, To do oldest first. Work only on tickets assigned to `<user>`; Triage only when the user says so.
2. Start it before the first edit: `git` `POST {r}/issues/{n}/board` `{ "column": "doing" }` (nobody assigned: it assigns `<user>`). This is what keeps agents apart: starting a ticket already in progress is refused, naming who started it and its last push. That work is someone else's, even another session of the same user: leave it. Only the user, or a writer, stops it (`{ "column": "todo" }`); no timer does.
3. Do the work on the ticket's branch (its `branch`), push, open the pull request from it. Its merge closes the ticket. A pull request closed without merging, or the branch deleted, puts the ticket back in To do. Stopping without a pull request: `{ "column": "todo" }`.
4. A problem found along the way that the work in hand doesn't fix is filed with its own branch name and no assignee, so it lands in Triage; it is not fixed in passing (`git.md`, Filing a ticket). Assigning someone to a Triage ticket accepts it into To do: the repository's owner and collaborators do that, or an agent told to.

- A ticket that waits on another: `PATCH {r}/issues/{n}` `{ "blocked_by": [m] }`; the board shows it blocked until that one closes. Don't start a blocked ticket.
- Leave tickets with `needs_review` unless the user names them.
- A ticket that needs a decision only the user can make waits alone: ask once with your client's ask tool (2 to 4 choices, recommended first), put the answer in the body (`PATCH {r}/issues/{n}` `{ "body" }`), then do it.

## 2. Branch and checks

1. First fetch origin (`git fetch origin --prune`): the ticket's branch starts from `origin/<default>`, or, already pushed, merges it in (`git.md`, Working copy).
2. Commit with plain messages.
3. Run the checks from the repository's rules file where you work, in your own checkout: install a missing tool there rather than running anything on a mesh host. On a failure fix, commit and run them again before pushing.
4. Push (`git push -u origin <branch>`): every push starts the shared runners.
5. A broad change, or one to access control, stored formats or a protocol, gets a review by someone who did not write it before it merges.

## 3. Pull request and merge

1. Open it from the ticket's branch: `git` `POST {r}/pulls` `{ "title", "body", "head": "<its branch>", "base" }`, the body one line on the change.
2. Merge once its checks pass: `git` `POST {r}/pulls/{n}/merge` `{ "delete_branch_after_merge": true }`. A repository with pull request checks (a `pull_request` workflow) runs them on the head merged with the default branch, again each time that branch moves, and the merge waits for them. Its 409 says what to do:
   - a run `on this pull request merged with` the base still going: wait on it (`git_read` `{r}/actions/runs/{id}?wait=50`), then merge again;
   - `no checks ran` or `has no run`, or the branch is behind: `POST {r}/pulls/{n}/update` brings it up to date and starts them;
   - a failed run: read it (`git_read` `{r}/actions/runs/{id}/logs?failed=1`), fix, push, wait, merge;
   - conflicts: `git fetch origin && git merge origin/<default>` on the branch, resolve, run the checks, push.
3. The merge closes its ticket (Done at once).
4. A pull request whose ticket has `needs_review`: ask the owner once with your ask tool, showing the evidence, before merging.

Clean up after your merge: `git fetch origin --prune`, delete merged local branches.

## 4. The release

A repository whose release workflow (`{r}`'s `release_workflow` not null) declares `on: merged` (`quiet: 20m`, beside `workflow_dispatch`) releases on its own: that long after the last merge into its default branch that no release carries yet, the server dispatches it; in the repository the mesh runs, it then installs the release on every host. Nobody drives it.

- See where it stands: `git_read` `{r}/releases/next`: `stage` (`idle`, `waiting`, `releasing`, `installing`, `failed`), `due_at` (ms, when the timer releases), `merges` (what it will carry), `run`, `version`, `note` and, when failed, `failed_in` (`releasing` or `installing`). The repository's Releases page (`https://<domain>/<owner>/<repo>/releases`) shows the same with a countdown.
- Writers can act on it: `git` `POST {r}/releases/next` `{ "action": "now" }` releases at once (a run already going is followed), `hold` stops the timer, `resume` starts it again. The quiet spell is the workflow file's to change.
- The user wants the change on the mesh now: release now, then follow the run (`git_read` `{r}/actions/runs/{id}?wait=50&status=<last seen>`) and the install (`update.md`, `update_status`).
- `failed`: read `note` and the run's failed steps. A code failure gets a small `fix/<topic>` pull request; the next merge starts the timer again. A failure outside the code (an upload, a runner or a host: a 503, `try again`, unreachable) is rerun: `git` `POST {r}/actions/runs/{id}/rerun` (a 409 naming busy runners' runs: wait on one, then rerun). An install that failed is finished by hand (`update.md`: `fetch`, `start`, follow it to done).
- A release that broke something on the mesh: revert the pull request (`git revert -m 1 <merge sha>` on a `fix/<topic>` branch, body `Reverts pull request #<n>`), merge it and release now; then fix forward. Never roll a host back.

## Report

Lead with the result: merged, and the version on the mesh or when the timer releases it (`releases/next`), or where it stopped and why. Then one line per pull request (number, tickets, merge commit), tickets filed for others, decisions asked, calls refused.
