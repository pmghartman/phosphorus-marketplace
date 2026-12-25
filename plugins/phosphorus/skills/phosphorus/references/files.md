# Files

Find, read, edit, copy and organize files on the mesh's hosts. `files` reads (`action` `list`, `read`), `files_write` writes (`action` `write`, `change`, `copy`). A host's files are its whole drive, reached as the user through their saved login for that host (Settings > Access): a saved login reaches everything that login can, no saved login reaches nothing (`forbidden: no saved login for <host>`; say so and stop). A file location is host + the host's own path: `/home/ann/notes.md`, `C:/Users/ann/notes.md`.

1. Where to look: `files` `list` with no host lists the hosts with a saved login and their disks; with a host, its disks. Known folder: `files` `list` `host` `path` (`depth` up to 8; `stat: true` for one path). Unknown name: `list` from a likely folder (the user's home) with `match` (a name glob like `*.md`) and `depth`; there is no content search, so grep with `terminal_run` when the text inside matters.
2. Read with `files` `read`, paging with `from`. Binary or over 16MB: describe from `list` `stat: true`, inspect with `terminal_run` if needed.
3. Edit with `files_write` `write` `old`/`new` on an exact passage read just before; whole `text` only for new files; `open: true` shows it to the user.
4. Organize with `files_write` `change` (`op` `mkdir`, `rename` or `delete`, or `steps`). Delete moves to the host's trash: still only on the user's word, listing what goes.
5. Copy or move with `files_write` `copy` `from`/`to` `{host, path}`, on one host or across hosts; folders copy recursively, `move: true` removes the source once copied (to its trash). Check the target with `list` `stat: true` first, since it gets replaced.
6. Report host and path for every file touched.
