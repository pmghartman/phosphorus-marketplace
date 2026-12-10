# Services

## Web services and games

Publish, change, remove or check a web service, call a service's API, and start or stop a game server.

The services are at `https://<domain>/services` (one at `/services/<host>/<name>`; game servers are there too). Each host detects web servers listening on it and lists them for an admin to publish (discovered services, first in the store at `/services/new`). Publishing stores the port as the host's record in the mesh store, behind the phosphorus login. Removed records stay removed. Pages for services installed from the store are managed with `stacks` and `stack_control` instead of `service_edit`. With a domain and certificate (Settings › domain and DNS, `/settings/domain`) a service gets `<name>.<domain>`, or a path if another host already uses that name. Check `services` first.

- Read first, in parallel: `services`, `host_config` on the host.
- Publish or change: `service_edit` `host`, `name` (lowercase, digits, -), `port`, `public`; the scheme is sniffed. `dry_run: true` first, show the diff, then apply once the user agrees. `public: true` puts it on the internet; only when asked. Either way the proxy tells the service who is signed in (below, Who is signed in).
- Remove: `service_edit` `remove: true`, dry run first.
- Verify: `services` `host` `name` until it listens and is published, then the URL from `services`.
- Game: `games` `action: list` to find it, `game_control` `action: start` or `stop`, then `games` `action: log` if it doesn't come up.
- API: `service_request` `service`, `path`, `method`, `body`; `headers` for the service's own token only when the user gave one.

## Who is signed in

A service that needs to know who is using it reads the proxy's signed identity; it never asks for a name or password of its own.

- **Page**: `GET /.well-known/phosphorus/me` on the service's own origin, answered by the proxy: `{"user","name","admin"}`, or `null` for a visitor. Nothing to build in the service.
- **Server**: verify `X-Phosphorus-Identity` on each request (HTTP and WebSocket); absent for a visitor. It is `<payload>.<signature>`, both base64url without padding: the payload is JSON `{"v":1,"user","name","admin","aud","iat","exp"}`, the signature Ed25519 over the payload's base64url text. Accept it only when the signature checks against the mesh key, `aud` is `<host>:<port>` (this phosphorus host and the port the service listens on) and `exp` (unix seconds) is still ahead. The mesh key and host come from the local phosphorus, `GET http://127.0.0.1:8090/.well-known/phosphorus/identity` (`{"alg":"Ed25519","key":"<base64url>","host":"<host>"}`; fetch once, it doesn't change).
- `user` is the stable id to key a person's data on; `name` is the display name to show (the user name when they set none); `admin` is the mesh admin flag.
- `X-Phosphorus-User` and `X-Phosphorus-Admin` are still sent for older services, but anyone who reaches the port directly can set them: new code reads only the signed header.

JavaScript (Node 20+, Bun, Deno), no dependencies; Node: `meshUser(req.headers['x-phosphorus-identity'], req.socket.localPort)`, Bun: `meshUser(req.headers.get('x-phosphorus-identity'), server.port)`:

```js
// who is signed in, as phosphorus signed it; null for a visitor or a forged, garbled or stale header
const PHOS = process.env.PHOS_URL ?? 'http://127.0.0.1:8090';
let mesh = null;
let fetchedAt = 0;
const b64 = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
// the mesh key; again: fetched anew if the one held is over a minute old
function meshKey(again) {
  if (again && Date.now() - fetchedAt > 60000) mesh = null;
  if (mesh) return mesh;
  fetchedAt = Date.now();
  return (mesh = fetch(`${PHOS}/.well-known/phosphorus/identity`)
    .then((r) => (r.ok ? r.json() : Promise.reject(new Error(`phosphorus answered ${r.status}`))))
    .then(async (j) => ({ host: j.host, key: await crypto.subtle.importKey('jwk', { kty: 'OKP', crv: 'Ed25519', x: j.key }, 'Ed25519', false, ['verify']) }))
    .catch((e) => { mesh = null; throw e; }));
}
export async function meshUser(token, port) {
  const parts = typeof token === 'string' ? token.split('.') : [];
  if (parts.length !== 2) return null;
  try {
    const signed = (m) => crypto.subtle.verify('Ed25519', m.key, b64(parts[1]), new TextEncoder().encode(parts[0]));
    let m = await meshKey(false);
    // a key that changed since it was fetched
    if (!(await signed(m)) && !(await signed((m = await meshKey(true))))) return null;
    const c = JSON.parse(new TextDecoder().decode(b64(parts[0])));
    if (c.aud !== `${m.host}:${port}` || !(c.exp > Date.now() / 1000)) return null;
    return { user: c.user, name: c.name, admin: c.admin === true };
  } catch {
    return null;
  }
}
```

Rust: `ed25519-dalek` (2.x) and `serde_json`; fetch the published key once at start (a plain HTTP GET), then check each request's header:

```rust
use ed25519_dalek::{Signature, VerifyingKey};
pub struct MeshUser { pub user: String, pub name: String, pub admin: bool }
pub struct Identity { key: VerifyingKey, aud: String }
fn b64url(s: &str) -> Option<Vec<u8>> {
    let (mut out, mut acc, mut bits) = (Vec::new(), 0u32, 0);
    for c in s.bytes() {
        let v = match c { b'A'..=b'Z' => c - b'A', b'a'..=b'z' => c - b'a' + 26, b'0'..=b'9' => c - b'0' + 52, b'-' => 62, b'_' => 63, _ => return None };
        acc = (acc << 6) | v as u32;
        bits += 6;
        if bits >= 8 { bits -= 8; out.push((acc >> bits) as u8); }
    }
    Some(out)
}
impl Identity {
    // published: the JSON of /.well-known/phosphorus/identity; port: the one this service listens on
    pub fn new(published: &serde_json::Value, port: u16) -> Option<Identity> {
        let key: [u8; 32] = b64url(published["key"].as_str()?)?.try_into().ok()?;
        Some(Identity { key: VerifyingKey::from_bytes(&key).ok()?, aud: format!("{}:{port}", published["host"].as_str()?) })
    }
    pub fn user(&self, token: &str, now_s: u64) -> Option<MeshUser> {
        let (body, sig) = token.split_once('.')?;
        let sig: [u8; 64] = b64url(sig)?.try_into().ok()?;
        self.key.verify_strict(body.as_bytes(), &Signature::from_bytes(&sig)).ok()?;
        let c: serde_json::Value = serde_json::from_slice(&b64url(body)?).ok()?;
        if c["aud"].as_str()? != self.aud || c["exp"].as_u64()? <= now_s { return None; }
        Some(MeshUser { user: c["user"].as_str()?.into(), name: c["name"].as_str()?.into(), admin: c["admin"].as_bool() == Some(true) })
    }
}
```

Rust: fetch the key again (at most once a minute) when a token fails to verify, in case the mesh's key changed since start. A service in Docker can't reach the host's `127.0.0.1:8090` and sees its container port: give it the host's published key (`key` and `host`, read once from that host's phos, never through the domain, which answers with the edge's host) and the published host port as configuration.

## Installed services (the store)

Install, update or remove a service from the store (`/services/new`).

An installed service is a Docker Compose stack an admin installs on one host (the active host), where it runs. Its page is published as `<id>.<domain>` (plus aliases). Data is stored in `<phosphorus>/stacks/<id>/data` on that host.

- Read first, in parallel: `stacks` `action: list`, `mesh_hosts`.
- Find it: `stacks` `action: catalog` `q`, then with `source` and `ref` for its page: env fields, web port, data, and the check (`verdict`, why each host fits or not).
- Install: `stacks` `catalog` with `env` to check the values, then `stack_control` `install` with `source`, `ref`, `active`, `env`. Blank secret fields are generated; never invent a password. Follow `stacks` `list` until the active copy is running and healthy, then `services` for its URL.
- Update: `stack_control` `update` `id`. Remove: `remove` `id`; data is kept unless the user says to delete it (`keep_data: false`, which can't be undone).
- Importing data from an old install: stop the old one, copy its data into the stack's data folder on the active host with `terminal_run`, then install. A removed stack's data stays there for a reinstall.
- Messages, files, games, the git forge and the viewer are part of phosphorus, always on and carrying its version: nothing to install or remove.

`stack_control` acts at once on what the user asked for that service and host; it needs no further approval.
