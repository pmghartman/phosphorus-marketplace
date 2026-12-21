#!/usr/bin/env bash
# PreToolUse on edits, and on shell commands that commit or push: in a repository whose origin is the
# mesh's (mesh-origin.sh), fetch at most every 10 minutes per session and checkout, and stop the call
# (exit 2, reason to Claude) if the checkout is behind, so main moving mid-session is caught too.
in=$(cat)
field() { printf '%s' "$in" | sed -nE 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p' | sed -e 's/\\"/"/g' -e 's/\\\\/\\/g'; }

cmd=$(field command)
if [ -n "$cmd" ]; then
  # a shell command counts only when it commits or pushes; edits made through it land in a commit
  printf '%s' "$cmd" | grep -Eq '(^|[;&|( ])git( +-C +[^ ]+)? +(commit|push)( |$|;|&)' || exit 0
  path=$(printf '%s' "$cmd" | sed -nE 's/.*git +-C +("([^"]+)"|([^ ;&]+)).*/\2\3/p' | head -1)
  [ -n "$path" ] || path=$(printf '%s' "$cmd" | sed -nE 's/^ *cd +("([^"]+)"|([^ ;&]+)).*/\2\3/p')
  [ -n "$path" ] || path=$(field cwd)
else
  path=$(field file_path); [ -n "$path" ] || path=$(field notebook_path); [ -n "$path" ] || path=$(field cwd)
fi
[ -n "$path" ] || exit 0
dir=$path; while [ -n "$dir" ] && [ ! -d "$dir" ]; do dir=$(dirname "$dir"); done
top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0

# at most every 10 minutes per session and checkout; within that a call goes through even if behind
session=$(field session_id | tr -cd 'A-Za-z0-9_-')
mark="${TMPDIR:-/tmp}/phos-fetched-${session:-none}-$(printf '%s' "$top" | cksum | cut -d' ' -f1)"
[ -e "$mark" ] && [ -z "$(find "$mark" -mmin +10 2>/dev/null)" ] && exit 0

. "$(dirname "$0")/mesh-origin.sh"
mesh_origin "$top" || exit 0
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
echo "$top ($branch) is behind after a fetch just now:$msg commits. Update it before going on: $fix; a new branch starts from $base instead. Then retry; this check doesn't stop it again for 10 minutes." >&2
exit 2
