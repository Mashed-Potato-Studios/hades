# Charon Part 1: Sign in on this Mac

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A person signs in to Hades with Google or GitHub through an accounts server on the same Mac, using a kit that any Blood project can use.

**Architecture:** Small packages under `charon/`. The app asks the server for an attempt, opens the browser there, and catches a one-time code on a loopback port. It trades that code and its own secret for a session token. Nothing about a person is saved before that trade.

**Tech stack:** Blood 0.0.21, Blood's `http`, `sql`, `sql.sqlite`, `ui`, `ui.app` and `ui.desktop` packages, `/usr/bin/curl`.

## Global constraints

- The design is `docs/superpowers/specs/2026-12-24-charon-login-design.md`. Its section 7 (security rules) applies to every task.
- Charon never names or uses a `hades.*` package.
- No passwords. Provider secrets come from the environment or a private file, never from code.
- Tokens and one-time codes are 32 bytes from the operating system. The server stores only their SHA-256.
- An attempt lasts 10 minutes, a code 60 seconds, an unused session 30 days.
- No token, code or secret in a log, a message, an error or the event list.
- Files stay under 800 lines and functions under 50. Tests come first. Commits have no attribution line.
- No test contacts a real provider, the real Keychain or the real browser.

## What the experiments showed

Run on 2026-12-24 in a throwaway project.

| Question | Result |
|---|---|
| Does a window stay responsive while a thread listens on a local port? | Yes. Ticks came every 50 ms and the longest gap was 55 ms during 60 requests |
| Can a package that knows nothing of the app draw a screen in it? | Yes: `fn sign_in<Msg>(mut v: ui.View<Msg>, ..., to: \|Press\| -> Msg)` |
| Does Blood's generated API work on one Mac? | Yes: JSON enums, a 302 with `Location` and `Set-Cookie`, cookies in, typed errors as status codes |

## Changes to the design

Found while planning. The design document is updated with them.

1. **The app asks for the attempt first** (`POST /v1/attempts`) and gets the address to open. A server that is
   down is then reported in the app, not by a browser error page, and connecting a second provider can prove who
   is asking without a token in a web address.
2. **Nothing is saved until the app presents its secret.** Otherwise someone could send a person a link that
   connects that person's Google account to a stranger's account.
3. **No `Vault` of our own.** Blood's `ui.desktop.CredentialHost` already is one, with an in-memory layer for
   tests, as `sql.Db` is for the database.
4. **One more package, `charon.curl`,** because the server and the client both send requests through `curl`.
5. **`Listener`, `Mailer` and the devices screen** wait for part 2, where something uses them.
6. **A limit for each address** waits for part 3. On one Mac every request has the same address. The total limit
   is in this part.

## Files

| Folder | Files |
|---|---|
| `charon/core` | `people.blood`, `secrets.blood`, `rules.blood`, `core_tests.blood` |
| `charon/curl` | `curl.blood`, `curl_tests.blood` |
| `charon/api` | `api.blood` |
| `charon/server` | `provider.blood`, `profile.blood`, `store.blood`, `keys.blood`, `accounts.blood`, `serve.blood`, and tests |
| `charon/testing` | `pretend.blood` (provider), `browser.blood` (a browser for tests) |
| `charon/client` | `auth.blood`, `worker.blood`, `listen.blood`, `browser.blood`, `keychain.blood`, and tests |
| `charon/ui` | `look.blood`, `words.blood`, `logos.blood`, `sign_in.blood`, `account.blood`, and tests |
| `charon/example` | `app.blood`, `server.blood`, `gallery.blood` |
| `charon` | `workspace.blood`, `README.md`, `check.sh` (copies the folder elsewhere and builds it there) |
| `pkg/accounts` | Hades' own accounts server: settings and nothing else |

---

### Task 1: Core rules

**Produces:**

```blood
pub struct Person { id: str, name: str, email: str, picture: str }
pub struct Way { id: str, name: str }                     // one provider, as a person sees it
pub struct Profile { way: str, subject: str, name: str, email: str, verified: bool, picture: str }
pub fn new_secret() -> str needs { std.sys.Random } fails { std.os.Errno }   // 43 characters, base64url
pub fn is_secret(text: str) -> bool
pub fn fingerprint(secret: str) -> str                    // SHA-256, hex: what the server stores
pub fn challenge(secret: str) -> str                      // SHA-256, base64url: what PKCE sends
pub fn check_address(address: str) fails { BadAddress }   // https, or http to this Mac
pub fn clean_profile(p: Profile) -> Profile               // control characters out, lengths limited, email lower case
pub fn return_url(port: u16, state: str, code: str, problem: str) -> str
```

- [ ] Tests: SHA-256 against RFC 6234 and the system's `shasum`; the PKCE example from RFC 7636 (`dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk` gives `E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM`); addresses such as `http://localhost:4400@evil.example`, `http://localhost.evil.example` and `HTTP://…` are refused; the return address is always `http://127.0.0.1:PORT/`; ports below 1024 are refused.
- [ ] Run them and see them fail, write the code, run them again, commit.

### Task 2: Requests through `curl`

**Produces:** `pub layer charon.curl.Curl: http.Call needs { std.sys.Process, std.sys.Clock }`

- [ ] Tests: the settings written for `curl` quote every character that could end a value; a line break in a header is refused; plain `http` to another machine is refused; status, headers and body are read, also after a `100 Continue`; a body over the limit fails; the address, headers and body are only on standard input, never in the arguments; no redirect is followed.
- [ ] Code, one `BodyHandle` slot at a time, and commit.

### Task 3: The API

**Produces:** the service `charon.api.Accounts`, from which Blood makes `Accounts.App`, `Accounts.Client` and `Accounts.contract()`.

| Call | For | Answers |
|---|---|---|
| `GET /v1/ways` | App | The providers that are set up |
| `POST /v1/attempts` | App, signed in or not | The address to open. Signed in, it connects another provider |
| `GET /v1/go/{id}` | Browser | Sends it to the provider, with a cookie |
| `GET /v1/answer/{way}` | Browser | Sends it back to the app with a one-time code |
| `POST /v1/session` | App | `In`, `Connected`, `KnownEmail`, `Taken` or `Refused` |
| `GET /v1/me` | App | The person and their providers |
| `DELETE /v1/session` | App | Signs out |

### Task 4: Providers and profiles

A provider is data. A new one needs no change in Charon.

```blood
pub struct Provider {
    id: str, name: str
    authorize_url: str, token_url: str, scope: str
    profile: ProfileFrom                     // .IdToken { issuers } or .Fetch { user_url, emails_url }
    fields: Fields                           // which JSON names hold the ID, name, email and picture
}
pub fn google() -> Provider
pub fn github() -> Provider
pub service Keys { fn of(provider: str) -> AppKeys fails { KeyError } }   // KeysFromEnv, KeysFromFile(path)
```

- [ ] Tests: an identity token with the wrong issuer, audience, nonce or expiry, or with two or four parts, is refused; `email_verified` as `true`, `"true"` and missing; GitHub's numeric ID; GitHub's primary verified address is used and an unverified one never is; a keys file other people can read is refused, and the message names the file but shows nothing in it.

### Task 5: The accounts server

**Produces:** `charon.server.Live` (the layer behind the API), `charon.server.serve(Settings)`, the `Gate` service, and `charon.testing.Pretend` with `charon.testing.pretend(base)`.

- [ ] Tests of the whole flow in memory: a new person, the same person again, connecting a second provider, cancelling at the provider, signing out.
- [ ] Attacks, each of which must fail and change nothing: a code used twice; a code with another secret; an attempt finished in another browser; an attempt older than 10 minutes; a code older than 60 seconds; an unknown or repeated state; an answer from another provider; a known email from a new provider; an unverified email; connecting an identity that belongs to someone else; a session used after signing out, or after 30 days; more attempts than the limit.
- [ ] A test that reads every table and every answer after a full flow and finds no token, code or secret.
- [ ] A handler never stops the server: a database fault answers 500 and the next call works.

### Task 6: The client

**Produces:**

```blood
pub struct Auth { ... }                                   // in the app's state
pub enum Msg { Start { way: str }, Connect { way: str }, OpenAgain, Cancel, TryAgain, SignOut, ToggleMenu }
pub fn Auth.user(a: Auth) -> Option<Person>
pub fn Auth.update(mut a: Auth, m: Msg, w: Wires)         // passes the wish on to the thread
pub fn Auth.take_news(mut a: Auth, w: Wires)              // call on every tick
pub fn run(s: Settings, w: Wires) needs { ... }           // the thread
pub layer Keychain: ui.desktop.CredentialHost             // moved here from Hades
pub service Browser { fn open(url: str) fails { ... } }
```

- [ ] Tests, with the server in memory and a browser that follows links: signing in; the next start asks nothing; starting offline shows the last person and says so; a session removed at the server signs out here; cancel frees the port; a stranger's request to the port is ignored; an answer with the wrong state is ignored; the time limit; a sign-out while offline forgets the token here.

### Task 7: The screens

- [ ] `sign_in`, `waiting`, `account_button`, `account_menu`, with `Look` (dark, light) and `Words`. Logos are drawn as shapes, so there are no picture files.
- [ ] Tests: every button has a name and works from the keyboard; the last way used says so in words; the problem line shows; each screen draws in both looks.
- [ ] Draw them, look at them, and compare them with the approved mockup.

### Task 8: The example, outside this repository

- [ ] `charon/example`: one app and one server, each under 40 lines of its own code, with the pretend provider as the default so it runs without any registration.
- [ ] `charon/check.sh` copies `charon/` to a new folder and checks, tests and builds it there.
- [ ] A real run: server and pretend provider as processes, sign-in done with `curl` as the browser.

### Task 9: Hades

- [ ] Setup starts with **Sign in**, with **Work without an account**. The name fills in the next step. An account button stands at the top right.
- [ ] `pkg/accounts` is the server for Hades. Its keys file is in the Hades data folder.
- [ ] Tests: setup order, name filled in only while empty, skipping is remembered, offline start.
- [ ] Update both designs and write how to register at Google and GitHub.

### Task 10: Check everything

- [ ] A security review and a code review. Fix what they find, with a test for each fault.
- [ ] Every test without cache, lint, the copy check, pictures looked at, the six start cases of Hades.
- [ ] Write down what was not verified.
