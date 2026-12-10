# Run on hosts

Run a command or script on one host or every host as the user, with `terminal_run`.

1. Host from the request, checked against `mesh_hosts`; "all" means every phosphorus host, called in parallel.
2. `terminal_run` `host`, `command`. With a saved login it defaults to a persistent session (cd and env carry over between calls); `mode: ssh` for a clean shell when earlier state could interfere. Write a file with a quoted heredoc in the command (`cat > path <<'EOF'`).
3. Anything that changes the machine (installs, restarts, deletes, writes outside /tmp) only when the user plainly asks.
4. `wait_s` caps at 600. Builds and repository checks are not run on hosts: they run where you work, in your own checkout.
5. Report the exit code and relevant output, errors verbatim; for "all", one row per host. Don't retry on a non-zero exit; report it. No saved login for the host: say so; the user saves one in Settings › account, host logins (`https://<domain>/settings/account`).
