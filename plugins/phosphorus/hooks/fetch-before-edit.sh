#!/usr/bin/env bash
# PreToolUse on edits: once per session and repository whose origin is git.<domain>,
# fetch and stop the edit (exit 2, reason to Claude) if the checkout is behind.
in=$(cat)
field() { printf '%s' "$in" | sed -nE 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p' | sed -e 's/\\"/"/g' -e 's/\\\\/\\/g'; }

path=$(field file_path); [ -n "$path" ] || path=$(field notebook_path); [ -n "$path" ] || path=$(field cwd)
[ -n "$path" ] || exit 0
dir=$path; while [ -n "$dir" ] && [ ! -d "$dir" ]; do dir=$(dirname "$dir"); done
top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0

# once per session and checkout; a later edit goes through even if still behind
session=$(field session_id | tr -cd 'A-Za-z0-9_-')
mark="${TMPDIR:-/tmp}/phos-fetched-${session:-none}-$(printf '%s' "$top" | cksum | cut -d' ' -f1)"
[ -e "$mark" ] && exit 0

url=$(git -C "$top" config --get remote.origin.url) || exit 0
host=${url#*://}; host=${host#*@}; host=${host%%[/:]*}
case "$host" in git.*) ;; *) exit 0 ;; esac
: > "$mark"

GIT_TERMINAL_PROMPT=0 git -C "$top" -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=10 fetch --quiet --prune origin 2>/dev/null || exit 0

base=$(git -C "$top" symbolic-ref --short -q refs/remotes/origin/HEAD 2>/dev/null)
[ -n "$base" ] || { git -C "$top" rev-parse -q --verify origin/main >/dev/null && base=origin/main; }
up=$(git -C "$top" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)
branch=$(git -C "$top" symbolic-ref --short -q HEAD || echo "detached HEAD")

msg=""
for ref in $base $up; do
  case " $seen " in *" $ref "*) continue ;; esac; seen="$seen $ref"
  n=$(git -C "$top" rev-list --count "HEAD..$ref" 2>/dev/null) || continue
  [ "$n" -gt 0 ] && msg="$msg $ref +$n"
done
[ -n "$msg" ] || exit 0

if [ "origin/$branch" = "$base" ]; then
  fix="git pull --ff-only"
else
  fix="git merge $base (resolve, run the checks)"
  [ -n "$up" ] && case "$msg" in *" $up +"*) [ "$up" != "$base" ] && fix="git merge $up, then $fix" ;; esac
fi
echo "$top ($branch) is behind after a fetch just now:$msg commits. Update it before editing: $fix; a new branch starts from $base instead. Then retry the edit; this check doesn't stop it again this session." >&2
exit 2
