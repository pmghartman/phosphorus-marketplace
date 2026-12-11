#!/usr/bin/env bash
# Stop: a pushed branch of a mesh repository (origin the mesh's, mesh-origin.sh) with commits not in the
# default branch keeps the session going once per tip, to open its ticket and merge it; never when the
# reply just ended asking the merge, which a reply to this would push off its last line.
in=$(cat)
field() { printf '%s' "$in" | sed -nE 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p' | sed -e 's/\\"/"/g' -e 's/\\\\/\\/g'; }

# already continuing because of a Stop hook: never loop
printf '%s' "$in" | grep -qE '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0
dir=$(field cwd); [ -n "$dir" ] && [ -d "$dir" ] || exit 0
top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0

. "$(dirname "$0")/mesh-origin.sh"
mesh_origin "$top" || exit 0

branch=$(git -C "$top" symbolic-ref --short -q HEAD) || exit 0
up=$(git -C "$top" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) || exit 0
base=$(git -C "$top" symbolic-ref --short -q refs/remotes/origin/HEAD 2>/dev/null)
[ -n "$base" ] || { git -C "$top" rev-parse -q --verify origin/main >/dev/null && base=origin/main; }
[ -n "$base" ] && [ "$up" != "$base" ] || exit 0
n=$(git -C "$top" rev-list --count "$base..$up" 2>/dev/null) || exit 0
[ "$n" -gt 0 ] || exit 0

# the reply's last line asks the merge ("Merge and close #12?"): it waits on the user, stay quiet.
# The client's last_assistant_message, else the transcript's last text
said=$(field last_assistant_message)
if [ -z "$said" ]; then
  tp=$(field transcript_path)
  command -v cygpath >/dev/null 2>&1 && [ -n "$tp" ] && tp=$(cygpath -u "$tp")
  [ -n "$tp" ] && [ -f "$tp" ] && said=$(tail -n 200 "$tp" | grep '"type":"assistant"' | grep '"type":"text"' | tail -n 1 |
    grep -oE '"text":"(\\.|[^"\\])*"' | tail -n 1)
fi
last=$(printf '%s' "$said" | awk '{ gsub(/\\n/, "\n"); print }' | sed -e 's/"$//' -e '/^[[:space:]]*$/d' | tail -n 1)
printf '%s' "$last" | grep -qiE 'merge.*\?[*_[:space:]]*$' && exit 0

# once per session and pushed tip
session=$(field session_id | tr -cd 'A-Za-z0-9_-')
tip=$(git -C "$top" rev-parse -q --verify "$up") || exit 0
mark="${TMPDIR:-/tmp}/phos-ship-${session:-none}-$tip"
[ -e "$mark" ] && exit 0
: > "$mark"

echo "$top ($branch) has $n pushed commits not in $base. If this session made them and they aren't merged yet, finish the phosphorus skill's ship job now: its ticket, the checks, up to date with $base, then end your reply asking the user whether to merge and close it, that question its last line. Already done or already asked: say so in a line and end with the same merge question again as the last line. Not yours: say so and stop." >&2
exit 2
