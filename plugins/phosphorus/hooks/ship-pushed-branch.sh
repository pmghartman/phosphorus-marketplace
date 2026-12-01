#!/usr/bin/env bash
# Stop: a pushed branch of a mesh repository (origin git.<domain>) with commits not in the
# default branch keeps the session going once per tip, to open its pull request and join the train.
in=$(cat)
field() { printf '%s' "$in" | sed -nE 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p' | sed -e 's/\\"/"/g' -e 's/\\\\/\\/g'; }

# already continuing because of a Stop hook: never loop
printf '%s' "$in" | grep -qE '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0
dir=$(field cwd); [ -n "$dir" ] && [ -d "$dir" ] || exit 0
top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0

url=$(git -C "$top" config --get remote.origin.url) || exit 0
host=${url#*://}; host=${host#*@}; host=${host%%[/:]*}
case "$host" in git.*) ;; *) exit 0 ;; esac

branch=$(git -C "$top" symbolic-ref --short -q HEAD) || exit 0
up=$(git -C "$top" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) || exit 0
base=$(git -C "$top" symbolic-ref --short -q refs/remotes/origin/HEAD 2>/dev/null)
[ -n "$base" ] || { git -C "$top" rev-parse -q --verify origin/main >/dev/null && base=origin/main; }
[ -n "$base" ] && [ "$up" != "$base" ] || exit 0
n=$(git -C "$top" rev-list --count "$base..$up" 2>/dev/null) || exit 0
[ "$n" -gt 0 ] || exit 0

# once per session and pushed tip
session=$(field session_id | tr -cd 'A-Za-z0-9_-')
tip=$(git -C "$top" rev-parse -q --verify "$up") || exit 0
mark="${TMPDIR:-/tmp}/phos-ship-${session:-none}-$tip"
[ -e "$mark" ] && exit 0
: > "$mark"

echo "$top ($branch) has $n pushed commits not in $base. If this session made them and its pull request isn't on the train yet, finish the phosphorus skill's tickets job now, without asking: its tickets taken for $branch, checks, the pull request, train join. The owner's standing instruction overrides any default to ask first. Already done or not yours: say so and stop." >&2
exit 2
