# Live teammates, part 1: Get online — Implementation Plan

> **For agentic workers:** you get one task from this plan. Read "Global Constraints" and your own task. The design is `docs/superpowers/specs/2026-12-25-hades-live-teammates-design.md`, sections 9 and 10. It is binding. Sharing projects, the hub and live updates are later parts: do not build them. REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Two people on two computers are in one team, through an account server on the internet.

**Architecture:** The accounts server that runs inside Hades today (Charon) becomes a Linux program of its own, `hades.server`, with Caddy in front for HTTPS. Charon learns what a server that everyone can reach needs: limits for each address, a page that says which device is asking, and a list of who may join. Hades gets one setting that says which server it uses.

**Tech Stack:** Blood 0.0.21, SQLite, Caddy, systemd, Debian 13. Built on this Mac with clang and lld 21 against Alpine's musl.

## Global Constraints

- Everything under "Global Constraints" in `docs/superpowers/plans/2026-12-25-ai-team-step-1.md` applies, also its lessons about Blood. The points below are added.
- Nothing in `charon/` may use a `hades` package.
- A server whose address is `http://127.0.0.1:PORT` behaves as it does today: no page, no limits for each address. Every other address is **open** (`Settings.is_open`), and gets both.
- The server listens only on 127.0.0.1. Caddy alone is reachable. The limits trust `X-Forwarded-For` for that reason only.
- One server process for one database. Nothing here is made for two.
- No secret in an argument, a log line, an error message or a backup.
- Never run `blood cache prune`: it empties the package cache of all projects on this computer.
- Workers do not start Docker, rent anything, or call Google, GitHub or Let's Encrypt.
- The code below was tried on 2026-12-25: the Blood code compiles and its new tests pass, and the install, backup and restore ran on Debian 13. Not run yet: `scripts/try-server.sh` as one script, changing the server in an open window, and the full tests of `pkg/app`, `charon/client` and `charon/ui`. Take the code over as it is. If it does not fit any more, keep its meaning and say so in the report.

## What the experiments showed

| Experiment | Result |
|---|---|
| Accounts server on Linux | Built on this Mac as one static file of 6 MB, for ARM and for Intel. Both ran on Linux: a whole sign-in with a made-up provider, database, backup |
| 200 open connections | Behind Caddy on Linux with one core: 12,000 entries, none missed, slowest 41 ms. The 10 listeners on real HTTPS through `curl` took at most 32 ms. 200 entries at once to 200 listeners took 0.8 s. The server used about 10 MB, Caddy 84 MB |
| A copied log | The log of the real goal, 354 entries in 4 tasks, copied one by one with the tasks taking turns and each entry sent twice. After every entry the copy gave the same task as the original |

So the hub can push with server-sent events as designed, and asking every second is not needed.

## What earlier reviews left for this part

`docs/superpowers/plans/2026-12-24-charon-part-2.md` lists faults that do no harm on one Mac.

| Fault | Answer |
|---|---|
| Signed-in calls have no limit, and events and sessions grow | Task 1: 600 calls a minute for each address, 20 sessions a person, events of 90 days |
| One stranger could use up all 200 sign-ins | Task 1: 20 sign-ins in ten minutes for each address, 2,000 in all |
| A stolen session can add the thief's own way in | Task 1: on an open server only within ten minutes of signing in |
| Every device has the same name | Task 3 |
| Two server processes | Not supported, see the constraints |
| A team can be handed to someone who did not agree | Stays: that person can hand it back or delete it |
| Events do not say who was removed | Stays until a screen shows events |

## Order

Tasks 1 and 3 touch different files and run at the same time. Task 2 needs task 1. Tasks 4 and 5 are the orchestrator's, not a worker's.

---

### Task 1: Charon is ready for a server that everyone can reach

**Files:**
- Create: `charon/server/limits.blood`, `charon/server/gate.blood`
- Modify: `charon/api/api.blood`, `charon/api/pages.blood`, `charon/server/accounts.blood`, `charon/server/serve.blood`, `charon/server/store.blood`, `charon/client/auth.blood`, `charon/client/worker.blood`, `charon/ui/words.blood`, `charon/testing/browser.blood`, `charon/README.md`
- Test: `charon/server/limits_tests.blood`, `charon/server/gate_tests.blood`, `charon/testing/open_tests.blood`, `charon/ui/ui_tests.blood`, `charon/client/client_tests.blood`

**Interfaces:**
- Consumes: nothing new.
- Produces, for task 2: `charon.server.Settings { address, providers, key: str = "", app: str = "This app" }`; `pub layer charon.server.PeopleFromFile(path: str): Gate needs { std.sys.Fs }`; `charon.server.serve(s: Settings, port: u16 = 4400)` as before.
- Also: `charon.api.Accounts.agree(id: str, site: Option<str>) -> http.Response` at `POST /v1/go/{id}`; `charon.server.Limits { calls: i64 = 600, sign_ins: i64 = 20 }`, `new_book`, `drop_book`, `layer PerAddress(limits: Limits, book: Book): http.App`; `charon.client.Trouble.SignInAgain`; `charon.testing.Tab.press(url, site)`.

- [ ] **Step 1: Write the tests**

Create `charon/server/limits_tests.blood`:

````blood
namespace charon.server

test "an address counts as itself, and version 6 as its network" {
    assert counted_as(.Some("203.0.113.9")) == "203.0.113.9"
    assert counted_as(.Some("2001:db8:1:2:aaaa::1")) == counted_as(.Some("2001:db8:1:2:bbbb::9"))
    assert counted_as(.Some("2001:db8:1:2::1")) != counted_as(.Some("2001:db8:1:3::1"))
    assert counted_as(.None) == "" && counted_as(.Some("nonsense")) == ""
}

test "attack: an address a caller made up is not believed" {
    assert counted_as(.Some("198.51.100.1, 203.0.113.9")) == "203.0.113.9"
}

test "a stretch of time ends, and too many addresses are counted together" {
    let w = new_window(std.crypto.SipKey.from_bytes([7u8; 16]))
    let said = [count(mut w, "a", 2, 1_000, 10), count(mut w, "a", 2, 1_000, 20), count(mut w, "a", 2, 1_000, 30), count(mut w, "b", 2, 1_000, 30), count(mut w, "a", 2, 1_000, 1_100)]
    assert said == [true, true, false, true, true]
}
````

Create `charon/server/gate_tests.blood`:

````blood
namespace charon.server

test "a list lets in who is on it, and everyone only with a star" {
    let list = "# the team\n Ada@Example.com \n\ntomas@example.com\n"
    assert is_listed(list, "ada@example.com") && is_listed(list, "Tomas@example.com")
    assert !is_listed(list, "eve@example.com") && !is_listed(list, "") && !is_listed(list, "# the team ")
    assert is_listed("*", "eve@example.com") && is_listed("*", "") && !is_listed("", "eve@example.com")
}
````

Create `charon/testing/open_tests.blood`:

````blood
/// A server that everyone can reach: it asks before a sign-in, and holds back each address.
namespace charon.testing

priv const OPEN: str = "https://accounts.example.com"

priv fn open_settings() -> charon.server.Settings { charon.server.Settings { address: OPEN, app: "Fernway", ..settings() } }

/// Begins a sign-in and returns the link the browser would open.
priv fn open_link(device: str) -> str needs { http.Call, std.sys.Random } fails { http.ClientError, std.os.Errno } {
    let b = charon.api.Begin { way: "github", challenge: charon.core.new_secret()?, port: PORT, state: charon.core.new_secret()?, device: device.clone() }
    charon.api.Accounts.Client { base: OPEN }.begin(.None, b)?.url.clone()
}

/// The status of a call that comes from the address `from`, as the web server in front would pass it on.
priv fn status_from(from: str, r: http.ClientRequest) -> u16 needs { http.Call } fails { http.ClientError, http.InvalidHeader } {
    http.Call.execute(r.clone().with_header("X-Forwarded-For", from)?)?.status
}

priv fn begin_from(from: str) -> u16 needs { http.Call, std.sys.Random } fails { http.ClientError, http.InvalidHeader, std.os.Errno } {
    let b = charon.api.Begin { way: "github", challenge: charon.core.new_secret()?, port: PORT, state: charon.core.new_secret()?, device: "Mac" }
    status_from(from, http.ClientRequest.post("$OPEN/v1/attempts").with_json(b))?
}

test "a page says which device is asking, and only its button goes on" {
    provide { std.sys.Clock.Test, std.sys.Random.Live, std.sys.SystemStdio, sql.sqlite.Memory, Pretend(people(), app_keys()), PretendCalls.App, http.Call.Loopback, charon.server.KeysFixed(app_keys()), charon.server.OpenGate, charon.server.Live(open_settings()) } {
        charon.server.open_store()?
        provide { charon.api.Accounts.App, http.Call.Loopback } {
            let url = open_link("Sam's <Mac>")?
            let tab = Tab {}
            let page = tab.visit(url)?
            assert page.status == 200 && page.to == "" && tab.cookie == ""
            assert page.body.contains("Sign in to Fernway?") && page.body.contains("Fernway on Sam's &lt;Mac&gt; is asking") && page.body.contains("Go on with GitHub")
            let on = tab.press(url)?
            assert on.status == 302 && on.to.starts_with("http://127.0.0.1:4401/github/authorize") && !tab.cookie.is_empty()
            assert query_of(on.to, "redirect_uri").contains("accounts.example.com")
        }
    }
}

test "attack: another website cannot press the button, and a made-up link says nothing" {
    provide { std.sys.Clock.Test, std.sys.Random.Live, std.sys.SystemStdio, sql.sqlite.Memory, Pretend(people(), app_keys()), PretendCalls.App, http.Call.Loopback, charon.server.KeysFixed(app_keys()), charon.server.OpenGate, charon.server.Live(open_settings()) } {
        charon.server.open_store()?
        provide { charon.api.Accounts.App, http.Call.Loopback } {
            let url = open_link("Mac")?
            let tab = Tab {}
            for site in ["cross-site", "same-site", "none", ""] { assert tab.press(url, site)?.status == 410 && tab.cookie == "" }
            assert tab.press(url)?.status == 302
            assert tab.visit("$OPEN/v1/go/${charon.core.new_secret()?}")?.status == 410
            wait(charon.core.ATTEMPT_MS)
            assert tab.visit(url)?.status == 410
        }
    }
}

test "attack: one address is held back, and another goes on" {
    provide { std.sys.Clock.Test, std.sys.Random.Live, std.sys.SystemStdio, sql.sqlite.Memory, Pretend(people(), app_keys()), PretendCalls.App, http.Call.Loopback, charon.server.KeysFixed(app_keys()), charon.server.OpenGate, charon.server.Live(open_settings()) } {
        charon.server.open_store()?
        let book = charon.server.new_book()?
        defer charon.server.drop_book(move book)
        provide { charon.api.Accounts.App } {
            provide { charon.server.PerAddress(charon.server.Limits { calls: 6, sign_ins: 2 }, book) } {
                provide { http.Call.Loopback } {
                    let near = "2001:db8:1:2::1"
                    assert begin_from(near)? == 200 && begin_from("2001:db8:1:2::2")? == 200 && begin_from(near)? == 429
                    assert begin_from("203.0.113.9")? == 200
                    // What the caller wrote itself comes first in the list and changes nothing.
                    assert begin_from("198.51.100.7, $near")? == 429
                    let ways = http.ClientRequest.get("$OPEN/v1/ways")
                    // Four calls of the six are used up. Other calls count too, and after a minute all is well.
                    assert status_from(near, ways.clone())? == 200 && status_from(near, ways.clone())? == 200 && status_from(near, ways.clone())? == 429
                    wait(60_000)
                    assert status_from(near, ways.clone())? == 200 && begin_from(near)? == 429
                    wait(540_000)
                    assert begin_from(near)? == 200
                }
            }
        }
    }
}

test "attack: an old session cannot add a way in, and a fresh one can" {
    provide { std.sys.Clock.Test, std.sys.Random.Live, std.sys.SystemStdio, sql.sqlite.Memory, Pretend(people(), app_keys()), PretendCalls.App, http.Call.Loopback, charon.server.KeysFixed(app_keys()), charon.server.OpenGate, charon.server.Live(settings()) } {
        charon.server.open_store()?
        let token = provide { charon.api.Accounts.App, http.Call.Loopback } { token_in(sign_in("google", "maya", "")?) }
        provide { charon.server.Live(open_settings()) } {
            provide { charon.api.Accounts.App, http.Call.Loopback } {
                assert begin_status(token)? == 200
                wait(charon.core.ATTEMPT_MS)
                assert begin_status(token)? == 403 && me_status(token) == 200
            }
        }
    }
}

test "a person has at most 20 sessions, and the list of events forgets" {
    provide { std.sys.Clock.Test, std.sys.Random.Live, std.sys.SystemStdio, sql.sqlite.Memory, Pretend(people(), app_keys()), PretendCalls.App, http.Call.Loopback, charon.server.KeysFixed(app_keys()), charon.server.OpenGate, charon.server.Live(settings()) } {
        charon.server.open_store()?
        provide { charon.api.Accounts.App, http.Call.Loopback } {
            let first = token_in(sign_in("google", "maya", "")?)
            wait(1_000)
            let others = token_in(sign_in("google", "tomas", "")?)
            let last = ""
            for _ in 0..charon.server.MOST_SESSIONS { wait(1_000); last = token_in(sign_in("google", "maya", "")?) }
            assert me_status(first) == 401 && me_status(last) == 200 && me_status(others) == 200
            assert count("sessions")? == charon.server.MOST_SESSIONS + 1 && count("events")? > 20
            wait(7_776_000_000)
            let _ = begin("google", "")?
            assert count("events")? == 0
        }
    }
}
````

Change `charon/testing/browser.blood`:

````diff
@@ -15,6 +15,14 @@ pub fn Tab.visit(mut t: Tab, url: str) -> Seen needs { http.Call } fails { http.
     Seen { status: a.status, to: a.headers.get("Location") ?? "", body: std.text.from_utf8_lossy(a.body) }
 }
 
+/// Presses the one button of the page at `url`, which sends the browser there again as a `POST`.
+pub fn Tab.press(mut t: Tab, url: str, site: str = "same-origin") -> Seen needs { http.Call } fails { http.ClientError } {
+    let r = http.ClientRequest.post(url).with_header("Sec-Fetch-Site", site) catch { _ => fail http.ClientError.Request { method: .Post, url: url.clone(), kind: .Connect { detail: "the header cannot be sent" } } }
+    let a = http.Call.execute(r)?
+    if a.headers.get("Set-Cookie") is .Some(set) { t.cookie = set.split(";")[0].clone() }
+    Seen { status: a.status, to: a.headers.get("Location") ?? "", body: std.text.from_utf8_lossy(a.body) }
+}
+
 /// The value of `name` in the query of `url`.
 pub fn query_of(url: str, name: str) -> str {
     let at = url.find("?") ?? url.len()
````


In `charon/ui/ui_tests.blood`, add `.SignInAgain` to the end of the list `all` (after `.OnlyHere`), so its words are checked with the others. In `charon/client/client_tests.blood`, add beside the other tests of answers from the server one in which `begin` is answered with status 403, and assert `k.shown.trouble == .Some(.SignInAgain)` and that the person is still signed in.

- [ ] **Step 2: See them fail**

Run: `blood check charon/testing`
Expected: refused, because `agree`, `PerAddress`, `Settings.app` and `MOST_SESSIONS` do not exist.

- [ ] **Step 3: The limits and the list**

Create `charon/server/limits.blood`:

````blood
/// How much one address may ask of a server that everyone can reach.
namespace charon.server

@derive(Copy, Eq)
pub struct Limits {
    /// All calls from one address in a minute. A whole office can share one.
    pub calls: i64 = 600
    /// Sign-ins begun from one address in ten minutes.
    pub sign_ins: i64 = 20
}

priv const CALLS_MS: i64 = 60_000
priv const SIGN_INS_MS: i64 = 600_000
/// More addresses than this at once are counted together, so that they cannot fill the memory.
priv const MOST_ADDRESSES: u64 = 20_000

/// Counts for one stretch of time, and begins anew with the next.
// ponytail: fixed stretches. Someone can use two stretches' worth around the border, which is still a limit.
priv struct Window { begun_ms: i64, seen: std.SecureMap<str, i64> }

/// Counts one more for `who` and says whether it is still within `most`.
priv fn count(mut w: Window, who: str, most: i64, length_ms: i64, now: i64) -> bool {
    if charon.core.is_over(w.begun_ms, length_ms, now) { w.begun_ms = now; w.seen.clear() }
    let known = w.seen.contains(who) || w.seen.len() < MOST_ADDRESSES
    let name = if known { who.clone() } else { "" }
    let n = (w.seen.get_cloned(name) ?? 0) + 1
    w.seen.insert(name, n)
    n <= most
}

/// Who an address counts as. One customer gets a whole /64 of version 6, so its last half says nothing. The
/// web server in front puts the address it sees last, and what a caller wrote before that is not believed.
pub fn counted_as(forwarded: Option<str>) -> str {
    let .Some(list) = forwarded else { return "" }
    let parts = list.split(",")
    match try std.sys.IpAddr.parse(parts[parts.len() - 1].trim()) {
        .Ok(.V4(ip)) => ip.text()
        .Ok(.V6(ip)) => std.sys.Ipv6Addr { hi: ip.hi, lo: 0 }.text()
        .Err(_) => ""
    }
}

priv struct Counts { calls: Window, sign_ins: Window }

priv fn new_window(key: std.crypto.SipKey) -> Window { Window { begun_ms: 0, seen: std.SecureMap.with_key<str, i64>(key) } }

/// What every address has asked so far. `drop_book` gives it back.
pub struct Book { cell: std.sync.Shared<std.sync.Mutex<Counts>> }

/// The key is random, so nobody can choose addresses that are slow to look up.
pub fn new_book() -> Book needs { std.sys.Random } fails { std.os.Errno } {
    let key = std.crypto.SipKey.random()?
    Book { cell: std.sync.Shared.new_mutex<Counts>(Counts { calls: new_window(key), sign_ins: new_window(key) }) }
}

pub fn drop_book(move b: Book) {
    let Book { cell } = move b
    std.sync.Shared.release_mutex(move cell)
}

/// Answers 429 to an address that asks too much.
pub layer PerAddress(limits: Limits, book: Book): http.App needs { http.App, std.sys.Clock } {
    fn routes(mut b: http.RouterBuilder) fails { http.RouteConflict } { http.App.routes(mut b)? }

    fn handle(mut req: http.Request) -> http.Response {
        let who = counted_as(req.header("X-Forwarded-For"))
        let begins = req.method() == http.Method.Post && std.bytes.eq(req.path(), "/v1/attempts")
        let now = now_ms()
        let fine = std.sync.Shared.with_mutex(book.cell, |mut c: Counts| -> bool {
            count(mut c.calls, who, limits.calls, CALLS_MS, now) && (!begins || count(mut c.sign_ins, who, limits.sign_ins, SIGN_INS_MS, now))
        })
        if fine { http.App.handle(mut req) } else { http.Response.empty(429).with_header("Retry-After", "60") }
    }
}
````

Create `charon/server/gate.blood`:

````blood
/// Ready-made answers to who may have an account.
namespace charon.server

priv const NOT_LISTED: str = "Only people on this server's list can join. Ask the person who runs it to add your email address."

/// Whether `email` is in a list with one address on each line. `*` lets everyone in, and `#` starts a note.
priv fn is_listed(list: str, email: str) -> bool {
    let wanted = std.text.lower(email.trim())
    let names = [std.text.lower(l.trim()) for l in list.lines() if !l.trim().starts_with("#")]
    names.any { n => n == "*" || (!wanted.is_empty() && n == wanted) }
}

/// Lets in the people a file names. Without the file it lets in nobody, so that a mistake opens no door. It is
/// only asked about new people: someone who has an account keeps it.
pub layer PeopleFromFile(path: str): Gate needs { std.sys.Fs } {
    fn refuses(p: charon.core.Profile) -> Option<str> {
        let list = try { std.sys.Fs.read_text(path)? } catch { _ => return .Some(NOT_LISTED) }
        // An address the provider did not check could be anybody's.
        if is_listed(list, if p.verified { p.email.clone() } else { "" }) { .None } else { .Some(NOT_LISTED) }
    }
}
````


- [ ] **Step 4: The page, and what an open server does differently**

The page needs no script and no cookie. `Sec-Fetch-Site` is set by the browser and no website can change it, so only a press on our own page counts.

Change `charon/api/api.blood`:

````diff
@@ -111,6 +111,11 @@ pub service Accounts {
     @http.get(path: "/v1/go/{id}", public: true)
     fn go(id: str) -> http.Response
 
+    /// The button on the page that `go` shows. `site` is the browser's own word on which page it was pressed.
+    @http.post(path: "/v1/go/{id}", public: true)
+    @http.headers(site: "Sec-Fetch-Site")
+    fn agree(id: str, site: Option<str>) -> http.Response
+
     /// The provider sends the browser here, and it is sent back to the app.
     @http.get(path: "/v1/answer/{way}", public: true)
     @http.query_params(code: "code", state: "state", error: "error")
````

Change `charon/api/pages.blood`:

````diff
@@ -13,9 +13,17 @@ pub fn redirect(url: str) -> http.Response { closed(http.Response.empty(302).wit
 priv fn escaped(text: str) -> str { text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;") }
 
 /// A plain page with one heading and one sentence, in the browser's light or dark look.
-pub fn page(status: u16, heading: str, words: str) -> http.Response {
-    let style = ":root{color-scheme:light dark}body{font:16px/1.5 system-ui,sans-serif;max-width:26rem;margin:22vh auto 0;padding:0 24px}h1{font-size:1.5rem;margin:0 0 8px}p{margin:0;opacity:.75}"
-    let body = "<!doctype html><html lang=\"en\"><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width\"><title>${escaped(heading)}</title><style>$style</style><h1>${escaped(heading)}</h1><p>${escaped(words)}</p></html>"
+pub fn page(status: u16, heading: str, words: str) -> http.Response { page_with(status, heading, words, "") }
+
+/// A page with one button, which sends the browser to this same address again as a `POST`.
+pub fn ask_page(heading: str, words: str, button: str) -> http.Response {
+    page_with(200, heading, words, "<form method=\"post\"><button>${escaped(button)}</button></form>")
+}
+
+/// `below` is markup of our own. Nothing from outside may be in it unless it went through `escaped`.
+priv fn page_with(status: u16, heading: str, words: str, below: str) -> http.Response {
+    let style = ":root{color-scheme:light dark}body{font:16px/1.5 system-ui,sans-serif;max-width:26rem;margin:22vh auto 0;padding:0 24px}h1{font-size:1.5rem;margin:0 0 8px}p{margin:0;opacity:.75}button{font:inherit;margin-top:24px;padding:10px 18px;border-radius:9px;border:1px solid;background:none;color:inherit;cursor:pointer}"
+    let body = "<!doctype html><html lang=\"en\"><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width\"><title>${escaped(heading)}</title><style>$style</style><h1>${escaped(heading)}</h1><p>${escaped(words)}</p>$below</html>"
     closed(http.Response.text(status, body).with_content_type("text/html; charset=utf-8"))
 }
 
````

Change `charon/server/accounts.blood`:

````diff
@@ -2,8 +2,9 @@
 namespace charon.server
 
 /// More sign-ins than this under way at once means that something is wrong.
-// ponytail: one limit for everybody. A limit for each address comes with the public server, which knows real addresses.
 pub const MOST_ATTEMPTS: i64 = 200
+/// The same for a server that everyone can reach. There, `Limits` holds back each address long before.
+pub const MOST_ATTEMPTS_OPEN: i64 = 2_000
 priv const DEVICE_LONGEST: u64 = 80
 priv const COOKIE: str = "charon"
 
@@ -16,8 +17,13 @@ pub struct Settings {
     /// else can then start a sign-in here, be it another program, another user or a web page. Empty lets
     /// everyone, as a server for many people must.
     pub key: str = ""
+    /// The app's name, for the page that asks before a sign-in. Only a server that others can reach shows it.
+    pub app: str = "This app"
 }
 
+/// Whether people on other machines can reach the server. Then it limits each address and asks before a sign-in.
+fn Settings.is_open(s: Settings) -> bool { charon.core.local_port(s.address) is .None }
+
 /// Who may have an account. `Some(why)` turns a new person away with that reason.
 pub service Gate default OpenGate {
     fn refuses(p: charon.core.Profile) -> Option<str>;
@@ -77,16 +83,26 @@ priv fn begin_attempt(s: Settings, session: Option<str>, b: charon.api.Begin) ->
     if session is .Some(_) {
         let .Some(token) = charon.api.token_of(session) else { return .Err(.NotSignedIn) }
         let .Some(owner) = session_owner(token, now)? else { return .Err(.NotSignedIn) }
+        // Whoever got hold of an old session could otherwise add a way in of their own, and keep it for good.
+        if s.is_open() && !is_fresh(token, now)? { return .Err(.NotAllowed) }
         person_id = owner
     }
     forget_old(now)?
-    if attempt_count()? >= MOST_ATTEMPTS { return .Err(.TooMany) }
+    if attempt_count()? >= (if s.is_open() { MOST_ATTEMPTS_OPEN } else { MOST_ATTEMPTS }) { return .Err(.TooMany) }
     let id = secret()?
     let device = charon.core.one_line(b.device, DEVICE_LONGEST)
     add_attempt(charon.core.fingerprint(id), charon.api.Begin { device, key: "", ..b.clone() }, person_id, now)?
     .Ok(charon.api.Begun { url: "${s.address}/v1/go/$id" })
 }
 
+/// Says which device is asking. Someone could have sent this link to a person who never pressed a button.
+priv fn ask_first(s: Settings, id: str) -> http.Response needs { Serving } fails { sql.Error } {
+    let .Some(w) = waiting(charon.core.fingerprint(id), now_ms())? else { return charon.api.over_page() }
+    let .Some(p) = s.find(w.way) else { return charon.api.over_page() }
+    let device = if w.device.is_empty() { "a computer without a name" } else { w.device.clone() }
+    charon.api.ask_page("Sign in to ${s.app}?", "${s.app} on $device is asking. Go on only if you just pressed the button there yourself. Otherwise close this page.", "Go on with ${p.way.name}")
+}
+
 priv fn send_browser_on(s: Settings, id: str) -> http.Response needs { Serving } fails { sql.Error } {
     let trip = Trip { state: secret()?, browser: secret()?, nonce: secret()?, verifier: secret()? }
     let .Some(way) = send_off(charon.core.fingerprint(id), trip, now_ms())? else { return charon.api.over_page() }
@@ -206,7 +222,14 @@ pub layer Live(s: Settings): charon.api.Accounts needs { Serving } {
     }
 
     fn go(id: str) -> http.Response {
-        try { send_browser_on(s, id)? } catch { e => { let _ = broken("go", "$e"); charon.api.over_page() } }
+        try { if s.is_open() { ask_first(s, id)? } else { send_browser_on(s, id)? } } catch { e => { let _ = broken("go", "$e"); charon.api.over_page() } }
+    }
+
+    fn agree(id: str, site: Option<str>) -> http.Response {
+        // Another website could press the button for the person. Every browser of today says where it was pressed.
+        let here = if site is .Some(from) { from == "same-origin" } else { false }
+        if !here { return charon.api.over_page() }
+        try { send_browser_on(s, id)? } catch { e => { let _ = broken("agree", "$e"); charon.api.over_page() } }
     }
 
     fn answer(way: str, code: Option<str>, state: Option<str>, error: Option<str>, browser: Option<str>) -> http.Response {
````

Change `charon/server/serve.blood`:

````diff
@@ -50,24 +50,35 @@ pub fn serve_until(s: Settings, on_tick: |u64| -> http.TickAction, port: u16 = 4
     let names = names_ready(s)?
     try { open_store()? } catch { e => fail StartError.Refused("The database cannot be used: $e") }
     let at = charon.core.local_port(s.address) ?? port
-    let first = true
     provide { Live(s), charon.api.Accounts.App } {
-        listen(at, { ms =>
-            if first {
-                first = false
-                std.sys.Stdio.eprintln("charon: ready at ${s.address}, sign in with ${std.text.join(names, " or ")}")
-            }
-            on_tick(ms)
-        })?
+        if !s.is_open() { listen_and_say(s, names, on_tick, at, MOST_CONNECTIONS)?; return }
+        let book = try { new_book()? } catch { std.os.Errno { .. } => fail StartError.Refused("The operating system gave no random bytes.") }
+        defer drop_book(move book)
+        provide { PerAddress(Limits {}, book) } { listen_and_say(s, names, on_tick, at, MOST_CONNECTIONS_OPEN)? }
     }
 }
 
+/// Says once, as soon as the port is open, that people can sign in.
+priv fn listen_and_say(s: Settings, names: Vec<str>, on_tick: |u64| -> http.TickAction, at: u16, most: u64) needs { http.App, std.sys.Net, std.sys.Poll, std.sys.Clock, std.sys.Stdio } fails { StartError } {
+    let first = true
+    listen(at, { ms =>
+        if first {
+            first = false
+            std.sys.Stdio.eprintln("charon: ready at ${s.address}, sign in with ${std.text.join(names, " or ")}")
+        }
+        on_tick(ms)
+    }, most)?
+}
+
 /// A Mac program may often hold only 256 files and connections, and the app around the server needs some too.
 priv const MOST_CONNECTIONS: u64 = 64
 
+/// A server of its own holds a browser or a call only for a moment, so this is far more than 200 people need.
+priv const MOST_CONNECTIONS_OPEN: u64 = 1_000
+
 /// Serves the `http.App` at hand on this machine, and says in words why it cannot. `stop` ends it.
-pub fn listen(port: u16, stop: |u64| -> http.TickAction) needs { http.App, std.sys.Net, std.sys.Poll, std.sys.Clock } fails { StartError } {
-    try { http.serve_with(port, http.ServeOptions { tick_ms: .Some(200), drain_ms: 1_000, max_conns: MOST_CONNECTIONS }, stop)? } catch {
+pub fn listen(port: u16, stop: |u64| -> http.TickAction, most: u64 = MOST_CONNECTIONS) needs { http.App, std.sys.Net, std.sys.Poll, std.sys.Clock } fails { StartError } {
+    try { http.serve_with(port, http.ServeOptions { tick_ms: .Some(200), drain_ms: 1_000, max_conns: most }, stop)? } catch {
         std.sys.IoError { kind, path: _ } => fail StartError.Refused("Port $port cannot be used ($kind). Another program may be using it.")
         _ => fail StartError.Refused("Two addresses of the server are the same.")
     }
````

Change `charon/server/store.blood`:

````diff
@@ -82,10 +82,16 @@ pub fn open_store() needs { sql.Db } fails { sql.Error } {
 
 priv const ATTEMPT_COLUMNS: str = "print, way, challenge, port, app_state, device, person_id, begun_ms, verifier, nonce, code_ms, profile"
 
+/// How long the list of who did what goes back: 90 days.
+priv const EVENTS_MS: i64 = 7_776_000_000
+/// More devices than this for one person are not devices any more. The one used longest ago is signed out.
+pub const MOST_SESSIONS: i64 = 20
+
 /// Removes what is over. Called when a sign-in starts, so nothing runs in the background.
 priv fn forget_old(now: i64) needs { sql.Db } fails { sql.Error } {
     let _ = sql"DELETE FROM attempts WHERE begun_ms <= ${now - charon.core.ATTEMPT_MS} OR begun_ms > ${now + charon.core.ATTEMPT_MS}".exec()?
     let _ = sql"DELETE FROM sessions WHERE used_ms <= ${now - charon.core.SESSION_MS}".exec()?
+    let _ = sql"DELETE FROM events WHERE at_ms <= ${now - EVENTS_MS}".exec()?
 }
 
 priv fn attempt_count() -> i64 needs { sql.Db } fails { sql.Error } { sql"SELECT count(*) FROM attempts".scalar<i64>()? }
@@ -104,6 +110,14 @@ priv fn send_off(print: str, t: Trip, now: i64) -> Option<str> needs { sql.Db }
         WHERE print = $print AND code_print = '' AND profile = '' AND begun_ms > ${now - charon.core.ATTEMPT_MS} RETURNING way".scalar_opt<str>()?
 }
 
+/// What the page before a sign-in has to say. Nothing if the link is made up, too old or used.
+@derive(sql.Row)
+priv struct Waiting { way: str, device: str }
+
+priv fn waiting(print: str, now: i64) -> Option<Waiting> needs { sql.Db } fails { sql.Error } {
+    sql"SELECT way, device FROM attempts WHERE print = $print AND code_print = '' AND profile = '' AND begun_ms > ${now - charon.core.ATTEMPT_MS}".query_opt<Waiting>()?
+}
+
 /// The attempt this answer belongs to, once. The state, the browser and the provider must all be the ones it left with.
 priv fn claim_answer(way: str, state: str, browser: str, now: i64) -> Option<Attempt> needs { sql.Db } fails { sql.Error } {
     sql"UPDATE attempts SET state_print = '', profile = '-' WHERE state_print = ${charon.core.fingerprint(state)} AND browser_print = ${charon.core.fingerprint(browser)}
@@ -163,6 +177,13 @@ priv fn add_identity(p: charon.core.Profile, person_id: str, now: i64) needs { s
 
 priv fn add_session(token: str, person_id: str, device: str, now: i64) needs { sql.Db } fails { sql.Error } {
     let _ = sql"INSERT INTO sessions(print, person_id, device, begun_ms, used_ms) VALUES(${charon.core.fingerprint(token)}, $person_id, $device, $now, $now)".exec()?
+    let _ = sql"DELETE FROM sessions WHERE person_id = $person_id AND print NOT IN (SELECT print FROM sessions WHERE person_id = $person_id ORDER BY used_ms DESC, begun_ms DESC LIMIT $MOST_SESSIONS)".exec()?
+}
+
+/// Whether the person signed in with this session within the last ten minutes.
+priv fn is_fresh(token: str, now: i64) -> bool needs { sql.Db } fails { sql.Error } {
+    let begun = sql"SELECT begun_ms FROM sessions WHERE print = ${charon.core.fingerprint(token)}".scalar_opt<i64>()? ?? 0
+    !charon.core.is_over(begun, charon.core.ATTEMPT_MS, now)
 }
 
 /// Times of use are kept to the hour, so that looking a session up rarely writes.
````


- [ ] **Step 5: What the client says**

Change `charon/client/auth.blood`:

````diff
@@ -31,6 +31,8 @@ pub enum Trouble {
     Ended
     /// Signed out here while the server could not be told.
     OnlyHere
+    /// Another way to sign in can only be added shortly after signing in.
+    SignInAgain
 }
 
 /// Everything the thread knows that a window may show. Each piece of news replaces the last.
````

Change `charon/client/worker.blood`:

````diff
@@ -70,6 +70,7 @@ priv fn trouble_of(e: http.ClientError) -> Trouble {
         // The server does not offer this provider any more.
         .Response { status: 400, .. } => .Provider
         .Response { status: 401, .. } => .Ended
+        .Response { status: 403, .. } => .SignInAgain
         .Response { status: 410, .. } => .TooLate
         .Response { status: 429, .. } => .Busy
         _ => .NoServer
````

Change `charon/ui/words.blood`:

````diff
@@ -39,6 +39,7 @@ pub struct Words {
     pub not_read: str = "Your saved sign-in could not be read. Sign in again."
     pub ended: str = "Your last sign-in has ended. Sign in again to go on."
     pub only_here: str = "You are signed out here. The server could not be told, so that sign-in ends there by itself later."
+    pub sign_in_again: str = "To add another way to sign in, sign out and in again first. That shows it is you."
     pub not_allowed: str = "Your role in this team does not allow that."
     pub not_there: str = "That is not there any more."
     pub dead_invite: str = "This invite no longer works. Ask for a new one."
@@ -225,6 +226,7 @@ pub fn Words.say(w: Words, t: charon.client.Trouble) -> str {
         .NotRead => w.not_read.clone()
         .Ended => w.ended.clone()
         .OnlyHere => w.only_here.clone()
+        .SignInAgain => w.sign_in_again.clone()
     }
 }
 
````


- [ ] **Step 6: Run every test of the parts that changed**

Run one after the other: `blood test charon/server --timeout 60`, `blood test charon/testing --timeout 60`, `blood test charon/client --timeout 60`, `blood test charon/ui --timeout 60`, `blood test pkg/accounts --timeout 60`
Expected: `failed=0 refused=0` each time. Then `blood check` for the whole workspace, and `blood lint` for `charon/server`, `charon/api`, `charon/testing`: no new advice about changed files.

- [ ] **Step 7: The readme**

In `charon/README.md`: the note at the top no longer says that a server on the internet is not built; it says that `docs/server.md` of Hades shows one, and the sentence about an outside review stays word for word. In the table "Change it", the row "Who may sign in" becomes "`OpenGate`, `PeopleFromFile`, or your own `charon.server.Gate`". Add a short part "A server that others can reach": `https` address, a web server in front that sets `X-Forwarded-For` itself, limits for each address, and the page before a sign-in, which shows `Settings.app`.

- [ ] **Step 8: Commit**

```bash
git add charon
git commit -m "feat: the accounts server can stand on the internet"
```

---

### Task 2: The server as a Linux program, with its install, backup and restore

**Files:**
- Create: `pkg/server/package.blood`, `pkg/server/server.blood`, `scripts/build-server.sh`, `scripts/try-server.sh`, `docs/server.md`, and in `deploy/`: `Caddyfile`, `hades-server.service`, `hades-backup`, `hades-backup.service`, `hades-backup.timer`, `hades-restore`, `install.sh`, `keys.env`, `people.txt`
- Modify: `docs/accounts.md`, `.gitignore`
- Test: `pkg/server/server_tests.blood`, `scripts/try-server.sh` (run in task 4)

**Interfaces:**
- Consumes from task 1: `charon.server.Settings.app`, `charon.server.PeopleFromFile(path)`.
- Produces: the program `hades.server.main`, which reads `HADES_ADDRESS` and `HADES_DATA` and listens on 127.0.0.1:4400; `scripts/build-server.sh x64|arm64 FOLDER`, which leaves `FOLDER/hades-server-x64/` and `FOLDER/hades-server-x64.tar.gz`; `scripts/try-server.sh FOLDER/hades-server-arm64`.

- [ ] **Step 1: Write the package and its tests**

Create `pkg/server/package.blood`:

````blood
/// The server that lets the people of a team find each other. For now it holds their accounts.
Package {
    name: "hades.server"
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio]
    deps: [
        Dep { name: "charon.core", caps: [.Random] }
        Dep { name: "charon.curl", caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Dep { name: "charon.server", caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio] }
        Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "sql.sqlite", source: .Blood, caps: [.Clock, .Fs, .Stdio] }
    ]
}
````

Create `pkg/server/server_tests.blood`:

````blood
namespace hades.server

test "the server says what is missing before it starts" {
    assert place_from("", "/var/lib/hades") is .Err(why) && why.contains("HADES_ADDRESS")
    assert place_from("https://team.example.com", "hades") is .Err(why2) && why2.contains("HADES_DATA")
    assert place_from("https://team.example.com", "/d") == .Ok(Place { address: "https://team.example.com", data: "/d" })
}

test "the settings are ones the accounts server accepts" {
    charon.server.check_settings(settings(Place { address: "https://team.example.com", data: "/d" }))?
}
````


- [ ] **Step 2: See them fail**

Run: `blood test pkg/server --timeout 60`
Expected: refused, because `place_from` and `settings` do not exist.

- [ ] **Step 3: The program**

Create `pkg/server/server.blood`:

````blood
/// Runs on a Linux computer that a team can reach. Caddy stands in front and does HTTPS.
///
///     HADES_ADDRESS=https://team.example.com HADES_DATA=/var/lib/hades hades-server
///
/// The data folder holds `accounts.db`, `keys.env` with the keys from Google and GitHub, and `people.txt` with
/// who may have an account.
namespace hades.server

priv const PORT: u16 = 4400

@derive(Eq, Show)
priv struct Place { address: str, data: str }

/// Where the server is and where it keeps things, or what is missing.
priv fn place_from(address: str, data: str) -> std.Result<Place, str> {
    if address.is_empty() { return .Err("Set HADES_ADDRESS to the address people reach this server at, such as https://team.example.com.") }
    if !data.starts_with("/") { return .Err("Set HADES_DATA to the full path of the folder for the server's data.") }
    .Ok(Place { address: address.clone(), data: data.clone() })
}

priv fn settings(p: Place) -> charon.server.Settings {
    charon.server.Settings { address: p.address.clone(), providers: [charon.server.google(), charon.server.github()], app: "Hades" }
}

bundle Machine = { std.sys.Fs, std.sys.Net, std.sys.Poll, std.sys.Process, std.sys.Clock, std.sys.Random, std.sys.Stdio }

/// Serves until the process ends, and returns why it could not.
priv fn run(p: Place) -> str needs { Machine } {
    try {
        provide { sql.sqlite.Open("${p.data}/accounts.db", .{}), charon.curl.Curl, charon.server.KeysFromFile("${p.data}/keys.env"), charon.server.PeopleFromFile("${p.data}/people.txt") } {
            charon.server.serve(settings(p), PORT)?
        }
        "It ended."
    } catch {
        charon.server.StartError.Refused { why } => why.clone()
        e => "The database in ${p.data} did not open: $e"
    }
}

pub fn main() -> u8 {
    provide { std.sys.SystemFs, std.sys.SystemProcess, std.sys.Net.Live, std.sys.Poll.Live, std.sys.Clock.Live, std.sys.Random.Live, std.sys.SystemStdio, std.sys.Env.Snapshot } {
        let place = place_from(std.sys.Env.var("HADES_ADDRESS") ?? "", std.sys.Env.var("HADES_DATA") ?? "")
        let why = match place { .Ok(p) => run(p), .Err(missing) => missing.clone() }
        std.sys.Stdio.eprintln("hades-server stopped. $why")
        1
    }
}
````


Run: `blood check pkg/server` and `blood test pkg/server --timeout 60`
Expected: `ok: check` and `passed=2 failed=0`.

- [ ] **Step 4: What the server's computer needs**

Create `deploy/Caddyfile`:

````
# Written by Hades' install.sh. A second run replaces it.
{
	servers {
		timeouts {
			read_header 10s
			read_body 20s
		}
	}
}

HADES_HOST {
	request_body {
		max_size 64KB
	}
	header Strict-Transport-Security "max-age=31536000"
	# Caddy sets X-Forwarded-For itself and drops what a caller wrote there. The limits rest on that.
	reverse_proxy 127.0.0.1:4400
}
````

Create `deploy/hades-server.service`:

````
[Unit]
Description=Hades server
After=network-online.target
Wants=network-online.target

[Service]
User=hades
EnvironmentFile=/etc/hades/server.env
Environment=HADES_DATA=/var/lib/hades
ExecStart=/usr/local/bin/hades-server
Restart=always
RestartSec=5
UMask=0077
LimitNOFILE=8192
MemoryMax=512M
NoNewPrivileges=yes
ProtectSystem=strict
ReadWritePaths=/var/lib/hades
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
CapabilityBoundingSet=

[Install]
WantedBy=multi-user.target
````

Create `deploy/hades-backup`:

````
#!/bin/sh
# Copies each database while the server goes on, checks the copy, and keeps the last 14 days.
set -eu
umask 077
data="${HADES_DATA:-/var/lib/hades}"
out="${HADES_BACKUPS:-/var/backups/hades}"
day="$(date -u +%Y-%m-%d)"
for db in "$data"/*.db; do
    [ -e "$db" ] || { echo "There is no database in $data."; exit 1; }
    name="$(basename "$db" .db)"
    part="$out/.$name.part"
    rm -f "$part"
    sqlite3 -cmd ".timeout 10000" "$db" ".backup '$part'"
    [ "$(sqlite3 "$part" 'PRAGMA integrity_check')" = ok ] || { echo "The copy of $name is damaged."; exit 1; }
    mv "$part" "$out/$name-$day.db"
done
find "$out" -name '*.db' -mtime +14 -delete
echo "Saved in $out for $day."
````

Create `deploy/hades-backup.service`:

````
[Unit]
Description=Backup of the Hades server's databases

[Service]
Type=oneshot
User=hades
UMask=0077
ExecStart=/usr/local/bin/hades-backup
````

Create `deploy/hades-backup.timer`:

````
[Unit]
Description=Backup of the Hades server's databases each night

[Timer]
OnCalendar=*-*-* 03:15:00
RandomizedDelaySec=20m
Persistent=true

[Install]
WantedBy=timers.target
````

Create `deploy/hades-restore`:

````
#!/bin/sh
# Puts back the databases of one day: hades-restore 2026-12-25. What is there now is kept beside them.
set -eu
umask 077
data="${HADES_DATA:-/var/lib/hades}"
out="${HADES_BACKUPS:-/var/backups/hades}"
day="${1:-}"
found="$(ls "$out"/*-"$day".db 2>/dev/null || true)"
if [ -z "$day" ] || [ -z "$found" ]; then
    echo "Name a day that has a backup. There are:"
    ls "$out" | sed -n 's/.*-\([0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}\)\.db$/\1/p' | sort -u
    exit 1
fi
for copy in $found; do
    [ "$(sqlite3 "$copy" 'PRAGMA integrity_check')" = ok ] || { echo "$copy is damaged, so nothing was changed."; exit 1; }
done
systemctl stop hades-server
aside="$data/before-restore-$(date -u +%Y%m%dT%H%M%S)"
mkdir "$aside"
for copy in $found; do
    name="$(basename "$copy" "-$day.db")"
    # The two files beside a database belong to it. Left behind, they would be read into the old copy.
    for f in "$data/$name.db" "$data/$name.db-wal" "$data/$name.db-shm"; do [ ! -e "$f" ] || mv "$f" "$aside/"; done
    install -o hades -g hades -m 600 "$copy" "$data/$name.db"
done
systemctl start hades-server
echo "The databases of $day are back. The ones from before are in $aside."
````

Create `deploy/install.sh`:

````sh
#!/bin/sh
# Installs or updates the Hades server on Debian 13: sudo ./install.sh team.example.com
set -eu
host="${1:-}"
here="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
bin=/usr/local/bin/hades-server
say() { echo "hades: $*"; }
[ "$(id -u)" = 0 ] || { say "Run this with sudo."; exit 1; }
case "$host" in ''|*[!a-z0-9.-]*) say "Name the server's address in small letters, such as team.example.com."; exit 1;; esac
[ -x "$here/hades-server" ] || { say "The program hades-server is not beside this script."; exit 1; }
if [ -e /etc/caddy/Caddyfile ] && ! grep -q "Hades' install.sh\|The Caddyfile is an easy way" /etc/caddy/Caddyfile; then
    say "/etc/caddy/Caddyfile is somebody else's, so nothing was changed. Move it away first."; exit 1
fi
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q caddy curl sqlite3 ca-certificates
id hades >/dev/null 2>&1 || useradd --system --home-dir /var/lib/hades --shell /usr/sbin/nologin hades
install -d -o hades -g hades -m 700 /var/lib/hades /var/backups/hades
install -d -m 755 /etc/hades
echo "HADES_ADDRESS=https://$host" > /etc/hades/server.env
for f in keys.env people.txt; do
    [ -e "/var/lib/hades/$f" ] || install -o hades -g hades -m 600 "$here/$f" "/var/lib/hades/$f"
done
sed "s/^HADES_HOST /$host /" "$here/Caddyfile" > /etc/caddy/Caddyfile
install -m 755 "$here/hades-backup" "$here/hades-restore" /usr/local/bin/
install -m 644 "$here/hades-server.service" "$here/hades-backup.service" "$here/hades-backup.timer" /etc/systemd/system/
[ ! -e "$bin" ] || cp -p "$bin" "$bin.before"
install -m 755 "$here/hades-server" "$bin.new" && mv "$bin.new" "$bin"
systemctl daemon-reload
systemctl enable -q --now hades-backup.timer caddy
systemctl reload caddy || systemctl restart caddy
systemctl enable -q hades-server
up() { systemctl restart hades-server; for _ in 1 2 3 4 5 6 7 8 9 10; do sleep 1; curl -q -s -f -m 2 -o /dev/null http://127.0.0.1:4400/v1/ways && return 0; done; return 1; }
if ! grep -q '^CHARON_[A-Z]*_ID=.' /var/lib/hades/keys.env; then
    say "Installed. Now put the keys into /var/lib/hades/keys.env and your address into /var/lib/hades/people.txt, then run this again."; exit 0
fi
if up; then say "Running at https://$host."; exit 0; fi
say "The new program did not start:"; journalctl -u hades-server -n 5 --no-pager -o cat || true
if [ -e "$bin.before" ]; then mv "$bin.before" "$bin"; up && say "The one from before is running again."; fi
exit 1
````

Create `deploy/keys.env`:

````
# From Google and GitHub, see docs/server.md. Nobody else may read this file.
CHARON_GITHUB_ID=
CHARON_GITHUB_SECRET=
CHARON_GOOGLE_ID=
CHARON_GOOGLE_SECRET=
````

Create `deploy/people.txt`:

````
# One email address on each line. Only these people can make an account. A line with only * lets everyone in.
````


Run: `chmod +x deploy/install.sh deploy/hades-backup deploy/hades-restore && for f in deploy/install.sh deploy/hades-backup deploy/hades-restore; do sh -n $f && echo ok; done`
Expected: `ok` three times.

- [ ] **Step 5: The build script**

Create `scripts/build-server.sh`:

````sh
#!/bin/sh
# Builds the Hades server for Linux on this computer and packs it with its install scripts:
#     scripts/build-server.sh x64|arm64 FOLDER
# Needs clang and lld 21 (`brew install llvm@21 lld@21`; elsewhere set CLANG and LLD). The first run fetches the
# C library's files from Alpine, about 60 MB, and keeps what it needs of them, about 25 MB.
set -eu
cd "$(dirname "$0")/.."
case "${1:-}" in x64) arch=x86_64;; arm64) arch=aarch64;; *) echo "Say x64 or arm64, and a folder for the result."; exit 1;; esac
out="${2:?Name a folder for the result.}"
clang="${CLANG:-/opt/homebrew/opt/llvm@21/bin/clang}"
lld="${LLD:-/opt/homebrew/opt/lld@21/bin/ld.lld}"
for tool in "$clang" "$lld"; do [ -x "$tool" ] || { echo "$tool is missing. See the top of this script."; exit 1; }; done
root="${HADES_SYSROOT:-$HOME/.cache/hades-sysroot}/$arch-1"
# Alpine removes a file when a newer one takes its place. Then the names and sums here have to be renewed.
sums_x86_64="
4fd10bd05784f596e5ff0adc724a94b71380fac0ac276bd257dd861e8b5822e6 gcc-14.2.0-r6.apk
04f3467bc967e705221a843fe4d3de5850db826e571686e0c0ed453d38cb5c59 libgcc-14.2.0-r6.apk
b0d7184f0e8d926961b82dff3d8a6a1f85db100dfc97e3fa1e6a25bbe9fd0f71 linux-headers-6.14.2-r0.apk
359890bc7c4dc5fee7a85192de60a471c987e4664767288578beca60a44db2c8 musl-1.2.5-r13.apk
2ca496dd68c0b340b50cf9940bc2f3312eac8b56ec2d3284a621be6f0c09ffb1 musl-dev-1.2.5-r13.apk"
sums_aarch64="
0224b985a055ef90324dee9a65c5683f28499f0798db23cae90b40ebba620772 gcc-14.2.0-r6.apk
ba1835eec3ad8a120efd3d5020e561d53553a0513763a08f509e3ce6d4baa9ca libgcc-14.2.0-r6.apk
08bc7264055d4ceca249e21f47875ccd7ae2dc7eaf49e235a83b1059e06d9089 linux-headers-6.14.2-r0.apk
d616c430bcbe0bf452b7f6ea2669f2cad14e85644a7599f4f495115d021742ef musl-1.2.5-r13.apk
9d100736f645f15c01da723c9bafd8a843ae847ef4334aa4c0f53405dcfa4dff musl-dev-1.2.5-r13.apk"
if [ ! -e "$root/complete" ]; then
    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT
    mkdir -p "$work/root"
    eval "sums=\$sums_$arch"
    echo "$sums" | while read -r sum file; do
        [ -n "$file" ] || continue
        curl -q -s -f -m 300 -o "$work/$file" "https://dl-cdn.alpinelinux.org/alpine/v3.22/main/$arch/$file" || { echo "$file is not there any more."; exit 1; }
        echo "$sum  $work/$file" | shasum -a 256 -c - >/dev/null || { echo "$file is not the file this script knows."; exit 1; }
        # Of the compiler only the start files and its own small library are needed.
        case "$file" in gcc-*) set -- --include '*crt*.o' --include '*libgcc*';; *) set --;; esac
        tar xzf "$work/$file" -C "$work/root" "$@" 2>/dev/null
        rm "$work/$file"
    done
    rm -rf "$root"; mkdir -p "$(dirname "$root")"
    touch "$work/root/complete"
    mv "$work/root" "$root"
fi
gcc="$(echo "$root"/usr/lib/gcc/*/*)"
mkdir -p "$out/hades-server-$1"
kit="$(cd "$out/hades-server-$1" && pwd)"
cc="$root/cc.sh"
printf '#!/bin/sh\nexec "%s" -Qunused-arguments --ld-path="%s" -B"%s" -L"%s" "$@"\n' "$clang" "$lld" "$gcc" "$gcc" > "$cc"
chmod +x "$cc"
BLOOD_MUSL_SYSROOT="$root" BLOOD_CC="$cc" blood build hades.server.main --target "$arch-unknown-linux-musl" -o "$kit/hades-server"
cp deploy/* "$kit/"
tar czf "$out/hades-server-$1.tar.gz" -C "$out" "hades-server-$1"
echo "Packed: $out/hades-server-$1.tar.gz"
````


Add the line `build/` to `.gitignore`. Then run: `chmod +x scripts/build-server.sh && scripts/build-server.sh arm64 build && file build/hades-server-arm64/hades-server`
Expected: `Packed: build/hades-server-arm64.tar.gz`, and `ELF 64-bit LSB executable, ARM aarch64, … statically linked`. The first run fetches about 60 MB from Alpine; this download is allowed.

- [ ] **Step 6: The trial script**

Create `scripts/try-server.sh`, make it executable, and check it with `sh -n`. Do not run it: it needs Docker, and task 4 does that.

````sh
#!/bin/sh
# Installs the packed server on a clean Debian in Docker and checks what a person would meet: signing in up to
# the provider, limits, backup, restore and an update that fails. It asks nothing of Google or GitHub.
#     scripts/try-server.sh FOLDER/hades-server-arm64     (x64 on an Intel computer)
set -eu
kit="$(cd "${1:?Name the unpacked folder from scripts/build-server.sh.}" && pwd)"
box="hades-try-$$"
trap 'docker rm -f "$box" >/dev/null 2>&1 || true' EXIT INT TERM
docker build -q -t hades-try - >/dev/null <<'D'
FROM debian:13-slim
RUN apt-get update -q && apt-get install -y -q --no-install-recommends systemd systemd-sysv dbus curl ca-certificates >/dev/null
CMD ["/sbin/init"]
D
docker run -d --name "$box" --privileged --cgroupns=private --tmpfs /run --tmpfs /run/lock -m 1g -v "$kit:/kit:ro" hades-try >/dev/null
sleep 4
docker exec -i "$box" sh -s <<'T'
set -u
bad=0
is() { if [ "$2" = "$3" ]; then echo "ok: $1"; else echo "FAILED: $1. Wanted $3, got $2"; bad=1; fi; }
A=https://team.localhost
S=0123456789012345678901234567890123456789012
data=/var/lib/hades
call() { curl -q -s -m 10 --cacert /var/lib/caddy/.local/share/caddy/pki/authorities/local/root.crt --resolve team.localhost:443:127.0.0.1 "$@"; }
code() { call -o /dev/null -w '%{http_code}' "$@"; }
begin() { "$@" -H 'content-type: application/json' -d "{\"way\":\"github\",\"challenge\":\"$S\",\"port\":45001,\"state\":\"$S\",\"device\":\"Sam <b>Mac\"}" $A/v1/attempts; }
cp -r /kit /root/kit; cd /root/kit
./install.sh team.localhost >/tmp/log 2>&1 || { tail -5 /tmp/log; exit 1; }
is "the first run asks for the keys" "$(grep -c 'Now put the keys' /tmp/log)" 1
sed -i 's/_ID=$/_ID=made-up/; s/_SECRET=$/_SECRET=made-up/' $data/keys.env
./install.sh team.localhost >/tmp/log 2>&1 || { tail -5 /tmp/log; exit 1; }
sleep 2
is "it answers over https" "$(code $A/v1/ways)" 200
is "plain http leads to https" "$(curl -q -s -o /dev/null -w '%{http_code}' --resolve team.localhost:80:127.0.0.1 http://team.localhost/v1/ways)" 308
is "only the server's own user reads its data" "$(stat -c '%a %U' $data $data/accounts.db $data/keys.env | tr '\n' ' ')" "700 hades 600 hades 600 hades "
go="$(begin call | sed 's/.*"url":"\([^"]*\)".*/\1/')"
is "the page names the device safely" "$(call "$go" | grep -c 'Hades on Sam &lt;b&gt;Mac is asking')" 1
is "another website cannot press the button" "$(code -X POST -H 'Sec-Fetch-Site: cross-site' "$go")" 410
is "the button leads to the provider" "$(call -o /dev/null -w '%{redirect_url}' -X POST -H 'Sec-Fetch-Site: same-origin' "$go" | cut -c1-40)" "https://github.com/login/oauth/authorize"
head -c 100000 /dev/zero | tr '\0' a > /tmp/big
case "$(code --data-binary @/tmp/big $A/v1/attempts)" in 4*|5*) echo "ok: a call that is too big is refused";; *) echo "FAILED: a big call got through"; bad=1;; esac
n=0; for i in $(seq 1 25); do [ "$(begin code -H "X-Forwarded-For: 198.51.100.$i")" = 200 ] && n=$((n + 1)); done
is "made-up addresses do not get around the limit" "$n" 19
systemctl start hades-backup; day="$(date -u +%Y-%m-%d)"
is "the backup is there" "$(sqlite3 /var/backups/hades/accounts-$day.db 'SELECT count(*) FROM attempts')" 20
sqlite3 $data/accounts.db 'DELETE FROM attempts'
hades-restore "$day" >/dev/null; sleep 2
is "the restore brings back what was lost" "$(sqlite3 $data/accounts.db 'SELECT count(*) FROM attempts')" 20
is "it answers after the restore" "$(code $A/v1/ways)" 200
printf '#!/bin/sh\nexit 1\n' > hades-server
./install.sh team.localhost >/tmp/log 2>&1 && { echo "FAILED: a broken update was taken for good"; bad=1; }
is "after a broken update the old program runs" "$(code $A/v1/ways)" 200
systemctl kill -s KILL hades-server; sleep 7
is "it comes back after a crash" "$(code $A/v1/ways)" 200
exit $bad
T
echo "The server works on a clean Debian."
````


- [ ] **Step 7: The guide**

Create `docs/server.md`:

````markdown
# A Hades server for your team

People on different computers need one server that all of them can reach. For now it holds accounts, teams and
invites. Working alone needs none of this.

> **Nobody outside the project has reviewed its security yet.** Until that has happened, let in only people you
> know. The list in `people.txt` does that.

## What you need

- A computer on the internet with Debian 13, a public address, and ports 80 and 443 open. The
  smallest that is offered will do: the server and Caddy together used under 100 MB of memory in our trials.
- A name for it, such as `team.example.com`, whose DNS entry points to that computer.
- GitHub or Google, or both, registered for that name.

## GitHub and Google

Do as in [accounts.md](accounts.md), with these addresses. GitHub allows one address for each app, so make a new
OAuth app instead of changing the one for `127.0.0.1`.

| Provider | Address it may send people back to |
| --- | --- |
| GitHub | `https://team.example.com/v1/answer/github` |
| Google | `https://team.example.com/v1/answer/google` |

While Google's consent screen is in testing, only the test users you add there can sign in.

## Install

On your own computer, from the Hades repository:

    scripts/build-server.sh x64 build       # arm64 for an ARM computer
    scp build/hades-server-x64.tar.gz YOU@team.example.com:

On the server:

    tar xzf hades-server-x64.tar.gz && cd hades-server-x64
    sudo ./install.sh team.example.com
    sudo nano /var/lib/hades/keys.env       # the keys from GitHub and Google
    sudo nano /var/lib/hades/people.txt     # one email address on each line
    sudo ./install.sh team.example.com      # starts it and says so

Then every member opens **Settings** in Hades, types `https://team.example.com` under **Account server**, saves,
and signs in. One makes the team and sends the others an invite link.

## Look after it

| To | Do this |
| --- | --- |
| Update | Copy the new package over and run `install.sh` again. If the new program does not start, the old one goes on |
| Let someone in | Add a line to `people.txt`. No restart is needed |
| See what it says | `sudo journalctl -u hades-server` |
| Make a backup now | `sudo systemctl start hades-backup` |
| Go back to a day | `sudo hades-restore 2026-12-25`. What was there before is kept beside it |

Every night the databases are copied to `/var/backups/hades`, and the last 14 days are kept. **They are on the
same disk.** Turn on the daily backups of the company you rent from, or copy that folder somewhere else. The keys
are not in the backups.

Taking someone off `people.txt` does not end their account. Remove them from the team in Hades.

## What it knows

Names, email addresses, picture addresses, teams, and what each computer is called. It keeps fingerprints of
sessions, never the sessions themselves. Whoever runs the server can read all of this. It keeps no list of
visitors' addresses: they are counted in memory for ten minutes, for the limits.
````


In `docs/accounts.md`, the two sentences "A teammate on another computer cannot reach your accounts server yet. That comes with part 3, which puts the server on the internet." become "A teammate on another computer cannot reach the server inside your Hades. For that your team needs [a server of its own](server.md)." In its table "What is kept where", add the row: "What your computer is called | In the list of devices on the server you sign in to. Only you see it there".

- [ ] **Step 8: Check the workspace and commit**

Run: `blood check` and `blood lint pkg/server`
Expected: `ok: check`, and no advice about the new files.

```bash
git add pkg/server deploy scripts docs .gitignore
git commit -m "feat: hades.server runs on Linux, with install, backup and restore"
```

---

### Task 3: Hades uses the server the person names

**Files:**
- Modify: `pkg/accounts/accounts.blood`, `pkg/app/types.blood`, `pkg/app/config.blood`, `pkg/app/update.blood`, `pkg/app/settings_view.blood`, `pkg/app/account_view.blood`, `pkg/app/main.blood`, `pkg/app/click_tests.blood`
- Test: `pkg/app/settings_view_tests.blood`, `pkg/app/account_tests.blood`

**Interfaces:**
- Consumes: `charon.core.check_address(address) fails { BadAddress }`, `charon.client.work(s: Settings, w: Wires)`, `charon.client.stop(w)`, all as they are.
- Produces: `hades.accounts.SERVICE: str`; `Config.server: str = ""`; `hades.app.server_of(c: Config) -> str`; `Msg.DraftServer { text }`. Task 5 changes only `SERVICE`.

- [ ] **Step 1: Write the tests**

Change `pkg/app/settings_view_tests.blood`:

````diff
@@ -220,3 +220,17 @@ priv fn settings_inside(outer: ui.Rect, inner: ui.Rect) -> bool {
     inner.w > 0.0 && inner.h > 0.0 && inner.x >= outer.x - 0.5 && inner.x + inner.w <= outer.x + outer.w + 0.5
 }
 
+
+test "the server is typed in Settings and saved with the rest" {
+    let s = settings_test_state()
+    let field = settings_box(["form", "server", "body", "address"])
+    assert settings_type_in(s, field, "https://team.example.com") == [Msg.DraftServer { text: "https://team.example.com" }]
+    let _ = update(mut s, .DraftServer { text: " https://team.example.com/ " })
+    let sent = update(mut s, .SaveSettings)
+    assert sent.len() == 1 && sent[0] is .SaveConfig { config } && config.server == "https://team.example.com" && server_of(config) == "https://team.example.com"
+    let _ = update(mut s, .DraftServer { text: "http://team.example.com" })
+    assert update(mut s, .SaveSettings).is_empty() && s.problem.contains("https://")
+    let _ = update(mut s, .DraftServer { text: "" })
+    let cleared = update(mut s, .SaveSettings)
+    assert cleared.len() == 1 && cleared[0] is .SaveConfig { config: c } && server_of(c) == hades.accounts.SERVICE
+}
````

Change `pkg/app/account_tests.blood`:

````diff
@@ -84,6 +84,17 @@ test "the splash waits for the account, but not for ever" {
     assert says(none, at(["account", "no_accounts", "why"])) == ""
 }
 
+test "missing keys of the server in this app do not matter with another server" {
+    let s = brand_new()
+    s.saved = .Some(Config { server: "https://team.example.com", ..default_config("mac-1") })
+    take_news(mut s, .Accounts("No keys yet."))
+    s.hear(charon.client.Shown { ways: [charon.core.Way { id: "github", name: "GitHub" }] })
+    let _ = s.wait(8)
+    assert s.screen is .Setup && says(s, at(["account", "no_accounts", "why"])) == ""
+    s.saved = .Some(default_config("mac-1"))
+    assert says(s, at(["account", "no_accounts", "why"])).contains("No keys yet.")
+}
+
 test "a later start without a connection opens as the last person" {
     let c = Config { name: "Mo", skip_model: true, skip_project: true, ..default_config("mac-1") }
     let s = State { screen: .Splash, ..a_state() }
````


In `pkg/app/click_tests.blood`, reach the new field with a real pointer in the Settings scene, at 1080 x 700 and 1360 x 860, in the way the other fields there are reached.

- [ ] **Step 2: See them fail**

Run: `blood check pkg/app`
Expected: refused, because `DraftServer`, `server_of` and `SERVICE` do not exist.

- [ ] **Step 3: The setting**

Change `pkg/accounts/accounts.blood`:

````diff
@@ -3,6 +3,10 @@ namespace hades.accounts
 
 pub const ADDRESS: str = "http://127.0.0.1:4400"
 
+/// Where Hades signs people in unless they name a server of their own. It becomes the address of the Hades
+/// service once that is on the internet.
+pub const SERVICE: str = ADDRESS
+
 /// How often it looks whether the keys have arrived.
 priv const LOOK_AGAIN_MS: u64 = 1_000
 
````

Change `pkg/app/types.blood`:

````diff
@@ -48,6 +48,8 @@ pub struct Config {
     /// The most tokens the whole team may use in a day. At the limit nothing new starts; work
     /// that has begun is finished.
     pub day_tokens: u64 = 5_000_000
+    /// The server with the person's account and teams. Empty means the one Hades comes with.
+    pub server: str = ""
 }
 
 priv fn like_builder(c: Config, own: RoleModel) -> RoleModel {
@@ -477,6 +479,7 @@ pub enum Msg {
     DraftMinutes { text: str }
     DraftAtOnce { text: str }
     DraftDayTokens { text: str }
+    DraftServer { text: str }
     DraftToolchains { text: str }
     SaveSettings
     DraftName { text: str }
````

Change `pkg/app/config.blood`:

````diff
@@ -136,6 +136,9 @@ pub fn check_config(c: Config) fails { BadConfig } {
     let _ = cfg_number("${c.day_tokens}", 1000, 1_000_000_000, day_tokens_rule)?
     if !c.name.is_empty() { check_name(c.name)? }
     if c.color >= AVATAR_COLORS { fail BadConfig.Field("The avatar colour must be from 0 to 4.") }
+    if !c.server.is_empty() {
+        try { charon.core.check_address(c.server)? } catch { charon.core.BadAddress.Refused { why } => fail BadConfig.Field("The server cannot be used. $why") }
+    }
     if c.device.is_empty() { fail BadConfig.Field("This computer needs a device name.") }
     for t in c.toolchains {
         if !cfg_toolchain_ok(t) {
@@ -144,6 +147,15 @@ pub fn check_config(c: Config) fails { BadConfig } {
     }
 }
 
+/// The address the account's calls go to.
+pub fn server_of(c: Config) -> str { if c.server.is_empty() { hades.accounts.SERVICE.clone() } else { c.server.clone() } }
+
+/// An address copied from a browser ends with a slash.
+priv fn server_typed(text: str) -> str {
+    let t = text.trim()
+    if t.ends_with("/") { t[0..t.len() - 1].clone() } else { t.clone() }
+}
+
 /// Turns typed settings into a config, or fails with a sentence that says what to fix.
 pub fn config_from(d: SettingsDraft) -> Config fails { BadConfig } {
     let turns = cfg_number(d.turns, 1, 1000, "Turns per batch must be a whole number from 1 to 1000.")?
@@ -152,7 +164,7 @@ pub fn config_from(d: SettingsDraft) -> Config fails { BadConfig } {
     let at_once = cfg_number(d.at_once, 1, hades.core.MAX_AT_ONCE, "Tasks at once must be a whole number from 1 to 5.")?
     let day_tokens = cfg_number(d.day_tokens, 1000, 1_000_000_000, "Tokens a day for the team must be a whole number from 1000 to 1,000,000,000.")?
     let toolchains = split_list(d.toolchains)
-    let c = Config { turns, tokens, command_minutes: minutes, at_once, day_tokens, toolchains, name: d.config.name.trim().clone(), ..d.config.clone() }
+    let c = Config { turns, tokens, command_minutes: minutes, at_once, day_tokens, toolchains, name: d.config.name.trim().clone(), server: server_typed(d.config.server), ..d.config.clone() }
     check_config(c)?
     c
 }
````

Change `pkg/app/update.blood`:

````diff
@@ -158,6 +158,7 @@ priv fn State.change_settings(mut s: State, msg: Msg) -> Vec<Command> {
         .DraftMinutes { text } => s.settings.command_minutes = text.clone()
         .DraftAtOnce { text } => s.settings.at_once = text.clone()
         .DraftDayTokens { text } => s.settings.day_tokens = text.clone()
+        .DraftServer { text } => s.settings.config.server = text.clone()
         .DraftToolchains { text } => s.settings.toolchains = text.clone()
         .CheckRole { role } => {
             if !s.role_is_saved(role) {
@@ -280,7 +281,7 @@ priv fn State.apply(mut s: State, msg: Msg) -> Vec<Command> {
         // `main.blood` has done these already.
         .ChooseFolder | .ShowFile | .ManageUsage | .Quit | .TitleBarDoubleClick | .Auth(_) => []
         .DraftName { .. } | .PickColor { .. } | .DraftRole { .. } | .DraftTurns { .. } | .DraftTokens { .. }
-        | .DraftMinutes { .. } | .DraftAtOnce { .. } | .DraftDayTokens { .. } | .DraftToolchains { .. } | .CheckRole { .. } | .SaveSettings
+        | .DraftMinutes { .. } | .DraftAtOnce { .. } | .DraftDayTokens { .. } | .DraftServer { .. } | .DraftToolchains { .. } | .CheckRole { .. } | .SaveSettings
         | .ToggleFace { .. } | .CloseFace => s.change_settings(msg)
         _ => s.draft_task(msg)
     }
````

Change `pkg/app/settings_view.blood`:

````diff
@@ -39,6 +39,16 @@ priv fn draw_limits(s: State, mut v: ui.View<Msg>) {
     }
 }
 
+priv fn draw_server(s: State, mut v: ui.View<Msg>) {
+    v.row("server", ui.Box { gap: GUTTER, align: .Start, w: .Fill, h: .Hug }) { mut v =>
+        section_head(mut v, "Account server", "Where your account and teams are.")
+        v.col("body", ui.Box { w: .Fill, max_w: BODY_MAX_W, gap: 10.0 }) { mut v =>
+            entry(mut v, "address", "Address", "The server Hades comes with", s.settings.config.server.clone(), |move text| .DraftServer { text })
+            v.text_box("hint", "Leave this empty unless your team runs its own server. Each server has its own accounts, so you sign in again after a change.", .Fill, .Hug, quiet_ink(mut v))
+        }
+    }
+}
+
 /// The title, and the way back. Only the list of settings is saved by a button.
 priv fn draw_settings_head(title: str, back: Msg, save: bool, mut v: ui.View<Msg>) {
     let big = title_ink(mut v, 28.0)
@@ -77,5 +87,6 @@ pub fn draw_settings(s: State, mut v: ui.View<Msg>) {
         draw_person(s, mut v)
         draw_model_sections(s, mut v)
         draw_limits(s, mut v)
+        draw_server(s, mut v)
     }
 }
````

Change `pkg/app/account_view.blood`:

````diff
@@ -4,9 +4,9 @@ namespace hades.app
 /// How wide the account button is.
 pub const ACCOUNT_W: f32 = 32.0
 priv const ACCOUNT_TOP: f32 = 26.0
-/// What this app is called in the person's list of devices. The config's own name for the machine is an ID
-/// made for the log, not words for a person.
-pub const DEVICE_NAME: str = "Hades desktop app"
+/// Stands in the list of devices when the computer does not say its name. The config's own name for the machine
+/// is an ID made for the log, not words for a person.
+pub const DEVICE_NAME: str = "Unnamed computer"
 
 pub fn account_words() -> charon.ui.Words { charon.ui.Words { app: "Hades" } }
 
@@ -33,7 +33,7 @@ priv fn draw_no_accounts(s: State, mut v: ui.View<Msg>) {
 pub fn draw_sign_in(s: State, mut v: ui.View<Msg>) {
     let rise = v.style(ui.Style { animate: true, fade_enter: true })
     v.col("account", ui.Box { h: .Fill, align: .Center, justify: .Center, style: rise }) { mut v =>
-        if !s.no_accounts.is_empty() { draw_no_accounts(s, mut v); return }
+        if !s.no_accounts.is_empty() && server_of(s.saved ?? s.settings.config) == hades.accounts.ADDRESS { draw_no_accounts(s, mut v); return }
         charon.ui.sign_in(mut v, s.auth, account_words(), account_look(s), .Some(Msg.SkipStep), { move m => .Auth(m) })
     }
 }
````


- [ ] **Step 4: The thread that goes on with another server**

`charon.client.stop` ends the client, and the name of the next server is already waiting for it. When Hades closes nothing waits, so it ends for good. The key and `OnlyOurs` belong to the server inside this app and are never used with another one.

Change `pkg/app/main.blood`:

````diff
@@ -80,7 +80,8 @@ priv const NEWS_MS: u64 = 100
 
 /// The account's parts: the wires to its screens, whether its server is up, what ends the server, and the key
 /// that only the server and the client know.
-struct Account { wires: charon.client.Wires, up: hades.accounts.Up, stop: std.sync.Channel<bool>, key: str }
+/// `servers` tells the client that it should go on with another server.
+struct Account { wires: charon.client.Wires, up: hades.accounts.Up, stop: std.sync.Channel<bool>, servers: std.sync.Channel<str>, key: str }
 
 /// Runs the accounts server and tells the window why nobody can sign in, or that people can.
 priv fn serve_accounts(dir: str, a: Account, w: hades.app.Wires) needs { hades.accounts.Machine } {
@@ -93,11 +94,38 @@ priv fn serve_accounts(dir: str, a: Account, w: hades.app.Wires) needs { hades.a
     a.up.set(false)
 }
 
+/// The first line a program writes, or nothing if it fails.
+priv fn line_from(program: str, args: Vec<str>) -> str needs { std.sys.Process, std.sys.Clock } {
+    let said = ""
+    let spec = hades.engine.RunSpec { program: program.clone(), args: args.clone(), timeout_ns: 5_000_000_000 }
+    let _ = hades.engine.run_streaming(spec, { bytes => said.push(std.text.from_utf8_lossy(bytes)); said.len() < 1_000 }) catch { std.sys.IoError { kind: _, path: _ } => return "" }
+    charon.core.one_line(said, 60)
+}
+
+/// What the person called this computer, for the page that asks before a sign-in and for the list of devices.
+priv fn computer_name() -> str needs { std.sys.Process, std.sys.Clock } {
+    let given = line_from("/usr/sbin/scutil", ["--get", "ComputerName"])
+    if !given.is_empty() { return given }
+    let host = line_from("/bin/hostname", [])
+    if host.is_empty() { hades.app.DEVICE_NAME.clone() } else { host }
+}
+
+/// The client for one server, until it is told to end. The key is only for the server inside this app.
+priv fn work_with(a: Account, server: str, device: str) needs { charon.client.Working } {
+    let ours = server == hades.accounts.ADDRESS
+    let set = charon.client.Settings { app: "Hades", server: server.clone(), device: device.clone(), key: if ours { a.key.clone() } else { "" } }
+    if ours { provide { hades.accounts.OnlyOurs(a.up) } { charon.client.work(set, a.wires) } } else { charon.client.work(set, a.wires) }
+}
+
 /// Runs the client. Without the server it still knows who was signed in last.
-priv fn keep_account(a: Account) needs { ui.desktop.CredentialHost, std.sys.Process, std.sys.Net, std.sys.Poll, std.sys.Clock, std.sys.Random } {
+priv fn keep_account(a: Account, first: str) needs { ui.desktop.CredentialHost, std.sys.Process, std.sys.Net, std.sys.Poll, std.sys.Clock, std.sys.Random } {
     provide { charon.curl.Curl, charon.client.MacBrowser, charon.client.MacClipboard } {
-        provide { hades.accounts.OnlyOurs(a.up) } {
-            charon.client.work(charon.client.Settings { app: "Hades", server: hades.accounts.ADDRESS, device: hades.app.DEVICE_NAME, key: a.key.clone() }, a.wires)
+        let device = computer_name()
+        let server = first.clone()
+        loop {
+            work_with(a, server, device)
+            // It ends when Hades closes, or because there is another server to go on with.
+            match a.servers.try_recv() { .Ok(next) => server = next.clone(), .Err(_) => return }
         }
     }
 }
@@ -140,8 +168,10 @@ priv fn open_outside(mut s: hades.app.State) needs { ui.desktop.Host } {
     try { ui.desktop.open_url(s.browser.address)? } catch { e => s.problem = "The browser did not open: $e" }
 }
 
-priv fn open_window(move s: hades.app.State, w: hades.app.Wires, account: charon.client.Wires, avatars: hades.app.Avatars) needs { ui.WindowHost, ui.desktop.Host, hades.app.TitleBar, hades.app.WebPane, Shells } {
+priv fn open_window(move s: hades.app.State, w: hades.app.Wires, a: Account, avatars: hades.app.Avatars) needs { ui.WindowHost, ui.desktop.Host, hades.app.TitleBar, hades.app.WebPane, Shells } {
     let still = s.still
+    let account = a.wires
+    let server = hades.app.server_of(s.settings.config)
     let r = ui.app.Runner.open<ui.app.Main, hades.app.Msg>()
     r.set_fonts(hades.app.fonts())
     r.set_idle_wait_ms(NEWS_MS)
@@ -186,6 +216,14 @@ priv fn open_window(move s: hades.app.State, w: hades.app.Wires, account: charon
             look_at = now + NEWS_MS * 1_000_000
             if take_outside(mut s, w, account) { r.invalidate(ui.app.MAIN) }
         }
+        let chosen = hades.app.server_of(s.saved ?? s.settings.config)
+        if s.saved is .Some(_) && chosen != server {
+            server = chosen.clone()
+            // What is shown belongs to the server before.
+            s.auth = charon.client.Auth {}
+            let _ = a.servers.try_send(chosen)
+            charon.client.stop(account)
+        }
         avatars.refresh(mut r, mut s)
         hades.app.keep_window(mut follow, mut r, mut s)
         hades.app.keep_shells(mut r, mut s, mut shells, w)
@@ -255,7 +293,7 @@ priv fn run_app(dir: str) needs { Mac, hades.app.WebLook, hades.accounts.Machine
         hades.engine.open_store()?
         let key = try { charon.core.new_secret()? } catch { _ => fail std.sys.IoError { kind: .Invalid, path: "/dev/urandom" } }
         let w = hades.app.new_wires()
-        let a = Account { wires: charon.client.new_wires(), up: hades.accounts.new_up(), stop: std.sync.Channel.unbounded<bool>(), key }
+        let a = Account { wires: charon.client.new_wires(), up: hades.accounts.new_up(), stop: std.sync.Channel.unbounded<bool>(), servers: std.sync.Channel.unbounded<str>(), key }
         let avatars = hades.app.new_avatars()
         scope {
             let avatar = fork { avatars.work() }
@@ -269,8 +307,8 @@ priv fn run_app(dir: str) needs { Mac, hades.app.WebLook, hades.accounts.Machine
             let work = fork { part_thread(.Work, dir, w) }
             let preview = fork { part_thread(.Preview, dir, w) }
             let accounts = fork { serve_accounts(dir, a, w) }
-            let account = fork { keep_account(a) }
-            open_window(hades.app.State { screen: .Splash, settings: hades.app.draft_of(config), still, terminal: hades.app.TerminalState { root: dir.clone() } }, w, a.wires, avatars)
+            let account = fork { keep_account(a, hades.app.server_of(config)) }
+            open_window(hades.app.State { screen: .Splash, settings: hades.app.draft_of(config), still, terminal: hades.app.TerminalState { root: dir.clone() } }, w, a, avatars)
             avatars.requests.close()
             hades.app.close_services(w)
             charon.client.stop(a.wires)
@@ -288,10 +326,11 @@ priv fn run_app(dir: str) needs { Mac, hades.app.WebLook, hades.accounts.Machine
             avatar.join_ok()
         }
         hades.app.drop_avatars(move avatars)
-        let Account { wires, up, stop, key: _ } = move a
+        let Account { wires, up, stop, servers, key: _ } = move a
         charon.client.drop_wires(move wires)
         hades.accounts.drop_up(move up)
         std.sync.Channel.release(move stop)
+        std.sync.Channel.release(move servers)
         hades.app.drop_wires(move w)
     }
 }
````


- [ ] **Step 5: Run the tests**

Run: `blood check pkg/app`, then `BLOOD_NO_VERDICT_CACHE=1 blood test pkg/app --timeout 60`, then `blood test pkg/accounts --timeout 60`
Expected: `failed=0 refused=0`. An old `settings.json` without `server` still loads: `config_tests` must have a test that decodes one, so add it if there is none.

- [ ] **Step 6: Look at it**

Run: `scripts/shots.sh /tmp/hades-workbench/shots-server settings@tall settings settings@small`
Expected: three pictures without errors. "Account server" is the last part of the form, on the same column as the others, and nothing is cut off. The tall picture may end above it: then scroll to it in a test scene and say so in the report.

- [ ] **Step 7: Commit**

```bash
git add pkg/accounts pkg/app
git commit -m "feat: the account server is a setting, and devices have their computer's name"
```

---

### Task 4: Try all of it on this Mac (orchestrator)

- [ ] Review and merge tasks 1 to 3. Then every test of every package without the cache, `blood check`, lint of the changed files, and `charon/check.sh`. That script needs ports 4400 and 4401; if the person's own Hades holds 4400, it waits until they have closed it. Never stop it for them.
- [ ] Start Docker if it is off, and remember that. `scripts/build-server.sh arm64 build && scripts/try-server.sh build/hades-server-arm64`. Expected: a line `ok:` for every check, none with `FAILED`, and "The server works on a clean Debian." Then the same with `x64`, with `DOCKER_DEFAULT_PLATFORM=linux/amd64`. Put Docker back as it was.
- [ ] Two windows on this Mac are two people: a throwaway server like `charon/example/server.blood` with made-up people on ports 4510 and 4511, and two builds of Hades with data folders in `/tmp` and with the session kept in memory instead of the Keychain. In both, type `http://127.0.0.1:4510` under "Account server" **with the keyboard and press Save with a real click**. Both sign in as different people. One makes a team, copies the invite link and the other joins with it. Each sees the other in the team, and each sees the real name of this computer under Devices.
- [ ] In one window: change the server back to empty while a sign-in waits in the browser. The wait ends, the first server's person is no longer shown, and nothing from the old server is sent to the new one. Change it again: the first person is signed in as before.
- [ ] Stop the throwaway server while both windows are open. Both say that they are offline, tasks go on, and both recover by themselves within 30 seconds of its return.
- [ ] Look at the sign-in page in a browser, light and dark, wide and as narrow as a phone.
- [ ] A security review of the change by the `security-reviewer` checklist: limits, the page, `X-Forwarded-For`, `PeopleFromFile`, the install script, file rights. Fix with a test for each fault.

### Task 5: Go online (orchestrator, together with the person)

Nothing here starts before the person has said yes to it. Renting costs money, and the accounts are theirs.

- [ ] **The person provides:** a small Linux server with Debian 13, 1 GB of memory and the daily disk backups of its company turned on; a web address that points to it; a GitHub OAuth app and, if wanted, a Google client for that address, as `docs/server.md` says. They type the keys into `keys.env` themselves, so that nobody else sees them.
- [ ] Only ports 22, 80 and 443 are open, and SSH takes keys and no passwords. Install as in `docs/server.md`, with only the person's own address and their first teammate's in `people.txt`.
- [ ] `HADES_ADDRESS` works from outside with a real certificate, and port 4400 does not answer from outside.
- [ ] **The restore is tried on the real server** before anyone depends on it: back up, make a team, restore, and the team is gone while the accounts are there. Then restore the copy that was set aside.
- [ ] Restart the whole computer. Everything comes back by itself.
- [ ] **Works when:** the person on their computer and a second person on another one, each signed in with their own GitHub or Google account, are in one team and see each other there.
- [ ] Decide with the person whether this server is the "Hades service". If so, `hades.accounts.SERVICE` becomes its address, in a commit of its own, and `docs/accounts.md` says that the server inside the app is reached by typing `http://127.0.0.1:4400`.
- [ ] Until the outside review, `people.txt` never holds `*`.
