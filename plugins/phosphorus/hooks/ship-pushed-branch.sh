#!/usr/bin/env bash
# Stop: a pushed branch of a mesh repository (origin the mesh's, mesh-origin.sh) with commits not in the
# default branch keeps the session going once per tip, to open its ticket and merge it; never when this
# turn already asked the merge (in its text or its ask tool), which a reply to this would only repeat.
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

# the merge already asked this turn ("Merge and close #12?"): it waits on the user, stay quiet.
# Anywhere in the reply, not only its last line (a summary may follow the question on its line), and in
# the transcript since the user's last prompt, where an ask tool's question (answered or not) shows too.
asked='merge and close #[0-9]+\?'
said=$(field last_assistant_message)
printf '%s' "$said" | grep -qiE "$asked" && exit 0
tp=$(field transcript_path)
command -v cygpath >/dev/null 2>&1 && [ -n "$tp" ] && tp=$(cygpath -u "$tp")
if [ -n "$tp" ] && [ -f "$tp" ]; then
  turn=$(tail -n 400 "$tp" | awk '/"type":"user"/ && !/"tool_result"/ && !/"isMeta":true/ { buf = ""; next } { buf = buf $0 "\n" } END { printf "%s", buf }')
  printf '%s' "$turn" | grep '"type":"assistant"' | grep -qiE "$asked" && exit 0
  [ -n "$said" ] || said=$(printf '%s' "$turn" | grep '"type":"assistant"' | grep '"type":"text"' | tail -n 1 |
    grep -oE '"text":"(\\.|[^"\\])*"' | tail -n 1)
fi
# an older wording of the question, ending the reply
last=$(printf '%s' "$said" | awk '{ gsub(/\\n/, "\n"); print }' | sed -e 's/"$//' -e '/^[[:space:]]*$/d' | tail -n 1)
printf '%s' "$last" | grep -qiE 'merge.*\?[*_[:space:]]*$' && exit 0

# once per session and pushed tip
session=$(field session_id | tr -cd 'A-Za-z0-9_-')
tip=$(git -C "$top" rev-parse -q --verify "$up") || exit 0
mark="${TMPDIR:-/tmp}/phos-ship-${session:-none}-$tip"
[ -e "$mark" ] && exit 0
: > "$mark"

echo "$top ($branch) has $n pushed commits not in $base. If this session made them and they aren't merged yet, finish the phosphorus skill's ship job now: its ticket, the checks, up to date with $base, then end your reply asking the user whether to merge and close it, that question its last line. Already merged, or the merge asked in an earlier turn and not answered: say so in one line and stop, without asking it again. Not yours: say so and stop." >&2
exit 2
