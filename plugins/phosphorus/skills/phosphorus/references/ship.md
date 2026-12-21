# Shipping a change

Any change to a mesh repository's code runs this job, a feature as much as a fix, whether or not the request named the mesh (a checkout whose origin is on the mesh's domain or `git.<domain>` is one). Branching, commits, pushes, the ticket and bringing it up to date need no question. The merge does: once the change is verified, ask the user once (step 3). Ask otherwise only what the request leaves open (which repository, a design choice).

Reads are `git_read`, writes `git`, paths under `{r}` = `/repos/{owner}/{repo}` (`git.md`). `<user>` is the user you act as. A `forbidden` answer is final: go on with the rest and name it in the report.

The path is: look at open work, branch, ticket, checks, ask, merge (one call: the forge brings the branch up to date and waits for its checks itself). The release follows on its own.

## 1. The ticket is the work

Work happens on tickets. A ticket not started has no branch (the API's issue, under `{r}/issues`); starting it gives it its branch on the same number, and from then on it is in progress (the API's pull request, under `{r}/pulls`); its merge finishes it. The site shows them in three lanes: Open, In progress, Done. You don't add a ticket for work you are asked to do now: open one from your branch.

Speak of tickets, never pull requests: to the user, in comments, titles and reports, a ticket is `#n` whether started or not. "Pull request" and `pulls` are only the API's names, for calls.

- **Size.** One ticket per coherent change: what the user asked for, with what it needs to work. Small related fixes go in the same ticket, not one each. Before opening one, look for a ticket in progress in the same area and add your commits to its branch instead: docs, tests and renames ride with the change they belong to. A fix or a missing test for a change not yet merged goes on its ticket; for one already merged, with the next change in that area. Never commit to the default branch directly unless the user asks.
- **Look before you start.** `git_read` `{r}/pulls?state=open`: read the titles, branches and, for any that touch the same area, `{r}/pulls/{n}` (its `overlaps` and files). Work already open for the same thing: build on that branch or leave it to its author, and say so. After your first push, read your own pull request's `overlaps`.
- **Talk on the ticket.** Where your change and another open one touch the same code or depend on each other, comment on theirs (`git` `POST {r}/issues/{n}/comments` `{ "body" }`), and on yours if it helps. A comment is for the people reading it: one to three plain sentences saying what overlaps and what you propose (merge order, who changes what). No logs, no headings, no "I noticed". Don't comment where there is nothing to settle.
- **Start its ticket.** The work is an open ticket not started (`git_read` `{r}/lanes`, its `open` lane, or `{r}/issues?state=open&q={words}`, or the one the user named): start it rather than opening another, `git` `POST {r}/issues/{n}/move` `{ "to": "doing", "branch": "<kind>/<topic>" }`, which makes the branch at the default branch's tip and puts #n in progress on it; then fetch and check out that branch. Starting a ticket adds you (the user you act as) to its assignees.
- **Claim what is close to it.** Before the first edit, read the Open lane (`git_read` `{r}/lanes`) for tickets closely related to your work: the same page, component or bug, or one your change will fix too or make easier now. Start each one you will do in this session, as above, each on its own `<kind>/<topic>` branch, so they show In progress and assigned to you and nobody else picks them up; then work each on its branch as its own ticket (one ticket per coherent change still holds: work that belongs in one change stays one ticket, and the others say in a comment that it carries them). Don't claim what you won't get to. A claim you then leave goes back before you stop: `POST {r}/issues/{n}/move` `{ "to": "open" }` while its branch has no commits of its own returns it to Open, deletes the branch and takes you off its assignees.
- **New tickets only when asked.** File one not started (`git` `POST {r}/issues` `{ "title", "body" }`) only when the user asks for it, or to record a security or data-loss problem you found and are not fixing. Title a short plain sentence; body two to four sentences: the problem and how anyone will know it is fixed. Other problems you find along the way go in your report, not in a ticket.
- **Plans are tickets.** A plan, design or proposal the user asks for (one that is not done in this request) goes into a ticket not started, the plan its description: `POST {r}/issues` `{ "title", "body" }`, markdown allowed in the body (headings, lists, tables). No branch, file, push or merge: it waits in the Open lane where everyone sees it, apart from work in progress. Revise it in place (`PATCH {r}/issues/{n}` `{ "body" }`) as the user decides, and say what changed in one comment when others follow it. Its parts are a checklist in its description (`- [ ] part`), never tickets of their own: work on a plan starts the plan itself (`move` to doing), one branch for all its parts. Tick a part when its work is on the branch (`PATCH {r}/issues/{n}` `{ "body" }`). A merge while any part is unticked is a stage: it goes into the default branch and out in the next release, and the ticket stays in progress on its branch, so a plan that must ship in stages merges once per stage. The merge after the last part is ticked closes the ticket and deletes its branch.
- **Loose ends.** A ticket of yours in progress is never left without a state the user sees. Before new work in a repository, and before every report, read `git_read` `/user/lanes`: its `doing` lane's tickets with you (the user you act as) on their assignees. One `ready` whose merge the user hasn't answered: list it in the report's Loose ends line as waiting for their merge (a list, not the question again). One stuck (a conflict, a failed check, `waits` naming something you can fix): fix it, or say in that line why not. One started whose branch has no commits and that you won't get to: hand it back (`move` to open). One with every part ticked and its last stage merged: merge it again to close it.
- **Releases waiting on a ticket.** Work that lands in several tickets and must not reach the mesh half done: file one ticket for the whole and set `holds_release` on it (`PATCH {r}/issues/{n}` `{ "holds_release": true }`), only when the user wants that; close it when the last piece merges, which lets the release go.

## 2. Branch and checks

1. First fetch origin (`git fetch origin --prune`): a new branch (`<kind>/<topic>`, `git.md`) starts from `origin/<default>`; one already pushed merges it in (`git.md`, Working copy).
2. Commit with plain messages.
3. Run the checks from the repository's rules file where you work, in your own checkout: install a missing tool there rather than running anything on a mesh host. On a failure fix, commit and run them again before pushing.
4. Push (`git push -u origin <branch>`): every push starts the shared runners.
5. A broad change, or one to access control, stored formats or a protocol, gets a review by someone who did not write it before it merges.

## 3. Ticket and merge

Open the ticket at the first push, so others see the work while it is going.

1. Open it (the API's pull request; a started ticket already is one: `PATCH {r}/pulls/{n}` `{ "title", "body" }` if its words need changing): `git` `POST {r}/pulls` `{ "title", "body", "head": "<branch>", "base" }`, the body one or two lines on the change.
2. Make it ready: the change verified on your side (the checks from the rules file, and the behaviour where it can be seen), no conflicts with the default branch (else merge `origin/<default>` on the branch, resolve, run the checks, push), and concerns raised on it answered. Being behind and checks still going are the merge's to wait out (step 4): don't call update or wait on runs for them.
3. Ask the user once, with your ask tool: **Merge and close #n?** (buttons Merge, Not yet), naming before it, in one line, what it changes and that it ships in the next release. The question ends the turn: where there is no ask tool it is the reply's last line, on its own, nothing after it. Once asked it is never asked again for the same tip: anything that sends you back after it (a stop hook) gets one line saying it waits on the user, not the question. No answer, or Not yet: leave it open, ready, and say so in the report; it stays a loose end (the rules above) until it merges or closes. Merge only on their yes, or without asking when the user said so for this work in advance.
4. Merge with one call: `git` `POST {r}/pulls/{n}/merge` `{ "delete_branch_after_merge": true }` (the lanes' `POST {r}/issues/{n}/move` `{ "to": "done" }` is the same). A 200 is merged (for a ticket with parts not all ticked, a stage: it stays open on its branch, which is kept). A 202 (`queued`, `waits`, `run`) means the forge brings the branch up to date and merges on its own, as you, once its checks pass (a repository with pull request checks runs them on the head merged with the default branch, again each time that branch moves): report it as merging and stop; don't poll, call update or wait on runs. If its checks then fail or an update conflicts, the forge drops the merge with a comment on the ticket. Only a 409 needs you:
   - a failed run: read it (`git_read` `{r}/actions/runs/{id}/logs?failed=1`), fix, push, and ask the merge again;
   - conflicts: `git fetch origin && git merge origin/<default>` on the branch, resolve, run the checks, push, and ask again;
   - a workflow on the default branch that doesn't parse, or rights you lack: say so in the report.
5. The merge closes the tickets it `closes`.

Clean up after your merge: `git fetch origin --prune`, delete merged local branches.

## 4. The release

Every repository with a release workflow (`{r}`'s `release_workflow` not null: a workflow with `on: merged`, or a `release.yml` with `workflow_dispatch`) releases on its own, the same way everywhere:

- **2 minutes after the last merge** not yet released, the server dispatches the release workflow. Merges close together go out in one release.
- **One release at a time.** A merge while a release runs waits for the next one. In the repository the mesh runs, the next release also waits until the mesh has finished installing the previous one, so installs never overlap.
- **Held while work is half done.** An open ticket with `holds_release` and a merged pull request holds the timer (`held_by`) until the ticket closes. A writer's `hold` holds it too.
- Nobody drives it: after the merge, report when it releases and stop, unless the user wants it on the mesh now.

- See where it stands: `git_read` `{r}/releases/next`: `stage` (`idle`, `waiting`, `releasing`, `installing`, `failed`), `due_at` (ms, when it releases; null while held, while `held_by` names tickets, or while the previous install runs), `merges` (what it will carry), `run`, `version`, `note` and, when failed, `failed_in` (`releasing` or `installing`). The repository's Pull requests page shows the same with a countdown.
- Writers can act on it: `git` `POST {r}/releases/next` `{ "action": "now" }` releases at once (a run already going is followed), `hold` stops the timer, `resume` starts it again. A workflow whose dispatch needs an input with no default gets no timer (`note` says why): release it by hand.
- The user wants the change on the mesh now: release now, then follow the run (`git_read` `{r}/actions/runs/{id}?wait=50&status=<last seen>`) and the install (`update.md`, `update_status`).
- `failed`: read `note` and the run's failed steps. A code failure gets a small `fix/<topic>` ticket; the next merge starts the timer again. A failure outside the code (an upload, a runner or a host: a 503, `try again`, unreachable) is rerun: `git` `POST {r}/actions/runs/{id}/rerun` (a 409 naming busy runners' runs: wait on one, then rerun). An install that failed is finished by hand (`update.md`: `fetch`, `start`, follow it to done).
- A release that broke something on the mesh: revert the ticket's merge (`git revert -m 1 <merge sha>` on a `fix/<topic>` branch, body `Reverts #<n>`), merge it and release now; then fix forward. Never roll a host back.

## Report

Lead with the result: merged, and the version on the mesh or when it releases (`releases/next`); or merging once its checks pass (a 202); or ready and waiting for the user's merge; or where it stopped and why. Then one line per ticket (#n, linked tickets, merge commit), plans filed as tickets, comments left on others' tickets, problems found and not fixed, decisions asked, calls refused. Last, **Loose ends**: every ticket of yours still in progress anywhere (`/user/lanes`), one line each with its state (ready and waiting for the user's merge, or stuck and why); none, nothing.
