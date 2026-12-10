# Sourced by the hooks: mesh_origin <checkout> succeeds when its origin is a mesh repository, on
# git.<domain> or on the domain itself (https://<domain>/<owner>/<repo>.git, #1531).
mesh_origin() {
  url=$(git -C "$1" config --get remote.origin.url) || return 1
  host=${url#*://}; host=${host#*@}; host=${host%%[/:]*}
  case "$host" in git.*) return 0 ;; esac
  # the apex: only an https origin, never the big forges, asked once of the host and remembered
  case "$url" in https://*) ;; *) return 1 ;; esac
  case "$host" in github.com|gitlab.com|bitbucket.org|codeberg.org|"") return 1 ;; esac
  command -v curl >/dev/null 2>&1 || return 1
  seen="${TMPDIR:-/tmp}/phos-origin-$(printf '%s' "$host" | cksum | cut -d' ' -f1)"
  if [ ! -e "$seen" ]; then
    # every phosphorus domain publishes its services' identity key here
    if curl -fsS --max-time 3 "https://$host/.well-known/phosphorus/identity" 2>/dev/null | grep -q '"Ed25519"'; then
      echo 1 > "$seen"
    else
      echo 0 > "$seen"
    fi
  fi
  [ "$(cat "$seen" 2>/dev/null)" = 1 ]
}
