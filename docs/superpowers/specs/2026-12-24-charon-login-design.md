# Charon: a login kit for Blood

Date: 2026-12-24. Status: approved, being built (part 1).

Named after the ferryman who decides who may cross into Hades.

## 1. Purpose

Blood has no login kit. Charon is one: ready-made sign-in screens, the client behind them, and an accounts
server, all in Blood. It is to Blood apps what Clerk is to web apps, but you run it yourself.

Hades is the first app that uses it. Charon never depends on Hades, so any Blood project can use it.

### Done when

- A person selects **Continue with Google** or **Continue with GitHub** in Hades, signs in in the browser, and
  is signed in in Hades. The next launch asks for nothing.
- A separate sample app, which shares no code with Hades, does the same in under 40 lines of its own code.
- A project can replace the look, the database, the providers and the place tokens are kept without changing
  Charon.

### Not included

- **Passwords.** Blood's cryptography is unaudited. Without passwords there is none to leak.
- Two-factor codes. Google, Apple and GitHub already do this.
- A hosted service that other people sign up to, billing, and SAML for large companies.
- Windows and Linux clients at first. Blood keeps no credentials there yet.

## 2. Packages

Each package has one job and can be used without the ones below it in this table.

| Package | Job | May touch |
|---|---|---|
| `charon.core` | People, identities, devices, teams, roles, invites and their rules | Nothing: no files, network or clock |
| `charon.curl` | Sends requests through the system's `curl`. The server and the client both use it | Starting `curl` |
| `charon.api` | The server's calls, declared once. Blood makes the routes and a typed client from it | Nothing itself |
| `charon.server` | Sign-in with providers, sessions, storage, limits | Network, database, clock, random |
| `charon.client` | Opens the browser, catches the answer, keeps the token, knows who is signed in | Browser, Keychain, network |
| `charon.ui` | The screens and pieces | Drawing only |
| `charon.testing` | A pretend provider and an in-memory setup, for the tests of apps that use Charon | Nothing |

`charon.example` is a small app and server that show all of it.

An app that wants its own screens uses `charon.client` alone. A server for a different kind of client uses
`charon.server` alone.

### Where it lives

It starts in the folder `charon/` of this repository, so both can change together. A check copies that folder
elsewhere and builds the example there, so a hidden dependency on Hades fails the check. For the first public
version the folder becomes its own repository with its history. Blood has no central registry; people add a
package straight from Git:

    blood pkg add github:OWNER/charon@v0.1.0 --path charon.ui

## 3. What a developer writes

These show the intended shape. Names may change while building.

The server:

```blood
provide { std.sys.Host, sql.sqlite.Open("accounts.db", .{}), charon.server.Curl, charon.server.SecretsFromEnv } {
    charon.server.serve(Settings {
        address: "http://127.0.0.1:4400"
        providers: [charon.server.google(), charon.server.github()]
    })?
}
```

The app keeps one `charon.client.Auth` in its state, passes its messages on, and draws:

```blood
if s.auth.user() is .Some(user) {
    charon.ui.account_button(mut v, user, look(), |m| .Auth(m))
} else {
    charon.ui.sign_in(mut v, s.auth, look(), |m| .Auth(m))
}
```

## 4. What can be replaced

| Part | Built in | How a project changes it |
|---|---|---|
| Look | Dark and light | Pass another `Look`: colours, fonts and corner radius. The app's name is in `Words` |
| Words | English | Pass another `Words` |
| Screens | `sign_in`, `waiting`, `account_button`, `account_menu`, `devices`, `team_switcher`, `members`, `invite` | Use some, or none, and draw from `Auth` |
| Providers | Google, GitHub, later Apple | A provider is plain data: its addresses, scopes and where the name and email are. A new one needs no change in Charon |
| Database | SQLite | Provide another `sql.Db` layer, such as PostgreSQL, which Blood has |
| Token storage | macOS Keychain | Provide another `ui.desktop.CredentialHost` layer, Blood's own interface for this |
| Email, for invites and sign-in links | None at first | Provide a `Mailer` layer |
| Who may join | Everyone the providers accept | Provide a `Gate` layer: it sees a new person before they are saved and says yes, or no with a reason |
| What happens after sign-in, sign-out or joining | Nothing | Provide a `Listener` layer |

The database and the token storage need no interface of our own, because Blood's `sql.Db` and
`ui.desktop.CredentialHost` already are one. The devices screen comes with
part 2, `Mailer` and `Listener` with part 3.

## 5. How signing in works

1. The app makes a random secret and its fingerprint (PKCE) and starts listening on a free port that only this
   Mac can reach. It sends the server the fingerprint and the port, and gets back an address to open. If the
   server is down, the app says so and no browser opens.
2. The server remembers the attempt for 10 minutes. When the browser arrives, the server ties the attempt to it
   with a cookie and sends it to the provider with a second secret of its own.
3. The person signs in on the provider's page. The provider sends the browser back to the server.
4. The server exchanges the provider's code directly with the provider and learns who it is. It throws the
   provider's token away. It saves nothing about the person yet.
5. The server sends the browser to the app's port on this Mac with a code that works once, for 60 seconds.
   The browser says that this tab can be closed.
6. The app exchanges that code, together with its secret from step 1, for a session token, and puts the token
   in the Keychain. Only now is a new person saved, or a second provider connected. The code alone is useless
 The code alone is useless
   to anyone who sees it. What a link someone else sent can do is in section 7.

One flow serves every provider. Apple refuses to answer to `localhost`, so it needs the server at a real web
address; steps 1, 5 and 6 stay the same.

## 6. What is stored

| Table | Holds |
|---|---|
| `people` | ID, name, email, picture address, when they joined |
| `identities` | Provider and the provider's own ID for the person. One person can have several |
| `sessions` | Fingerprint of the token, device name, first and last use, end |
| `attempts` | Sign-ins that are under way |
| `teams`, `members`, `invites` | Part 2. Roles are owner, admin and member |
| `events` | Who signed in, out, joined, or was removed, and when. No tokens |

- A person is recognised by provider and provider ID, never by email alone. If a new provider has an email
  that is already known, Charon asks the person to sign in the first way and then connect the second. Joining
  them silently would let someone take over an account.
- Tokens are 32 random bytes from the operating system. The server keeps only their SHA-256 fingerprint, so a
  stolen database signs nobody in.
- A session ends after 30 days without use, or at once when the person signs out or removes the device. Every
  request looks the session up, so there is no old token that still works, and no second refresh token.

## 7. Security rules

- Hades' own rule stays: Blood's unaudited TLS never carries secrets. Calls to providers and to the accounts
  server go through the system's `curl`, which checks certificates. A proven web server, Caddy, stands in
  front of the accounts server and does HTTPS.
- The accounts server listens only on its own machine and refuses to start with a public address that is not
  `https://`. The client refuses plain `http` except to this Mac.
- This Mac is always written `127.0.0.1`. `localhost` is refused, because it can also mean `::1`, where another
  program may listen while the server holds its port. That program would be handed the session.
- A server inside an app has a random key that only the app knows. Without it nobody can start a sign-in: no
  other program, no other user of the Mac and no web page.
- A server for many people cannot have such a key. There, someone who can already listen on a person's own
  machine could send that person a link and receive the code. Every login of this kind for desktop apps has this
  limit. Part 3 has to say on the page which device is asking.
- Signing out also ends connections to a second provider that were begun and not finished.
- SHA-256 from Blood is used for fingerprints and PKCE. Tests check it against the published examples.
- Blood cannot check the RS256 signatures on Google's and Apple's identity tokens. Charon only accepts such a
  token directly from the provider over a checked connection, which the OpenID standard allows in place of the
  signature. It still checks who issued it, for whom, until when, and that it belongs to this attempt.
- Apple needs a signed secret. The server makes it with the system's `openssl`.
- After sign-in the browser is only ever sent to `127.0.0.1`. The caller chooses the port, never the address.
- Codes and attempts work once. Attempts are limited in total, and from part 3 also for each address: on one Mac
  every request has the same one.
- Provider secrets come from the environment or a file only the server can read. They are never in the code,
  the database, a message or the event list.
- **An outside security review is required before strangers use it.** The readme says so until it has happened.

## 8. The screens

- **Sign in:** the app's name, one button for each provider, all with equal weight, and the one used last time
  is marked in words. Below them an app can offer to go on without an account.
- **Waiting:** "Finish in your browser", with **Open the browser again** and **Cancel**. It ends by itself
  after 10 minutes.
- **Account button and menu:** picture or initials, name, email, team, devices, sign out.
- **Devices:** each signed-in device, this one marked, with **Sign out** for the others.
- **Problems** say what happened and what to do: cancelled in the browser, no connection, the server refused
  this person, the attempt is too old.

Every control works from the keyboard and says its name to a screen reader. Provider logos follow each
provider's rules.

## 9. In Hades

- Setup starts with **Sign in**. It fills in the name for the next step, **You**, where it can be changed.
- In part 1 the accounts server runs inside Hades, on a thread of its own (`pkg/accounts`), so there is no
  second program to start. It uses `serve_until`, which ends when Hades closes. Its keys file and its database
  are in the Hades data folder. Without keys the screen says which file is missing, and Hades looks for it
  again every second. `docs/accounts.md` explains how to get the keys.
- The client's calls go out only while Hades' own server holds port 4400. If another program has the port, the
  saved session is never sent to it. Someone who was signed in stays so and is shown as offline. Anyone else is
  told why signing in does not work.
- The account button stands at the top right of the window. Before signing in it opens the sign-in screen.
- **Work without an account** stays possible, because tasks on one Mac need no server. Signing in is needed
  only for a team.
- Without a connection Hades opens as the last person who was signed in and says it is offline. Tasks go on.
- Signing in says who a person is. It does not pay for models: the OpenRouter or Claude key stays separate.
- The live team server of part 4 asks Charon who a person is and which team they are in.

The panels design was changed to match, in section 1 (order of work) and section 2 (the account).

## 10. Order of work

Each part gets its own plan and ends with something that works.

1. **Sign in on this Mac.** Core, API, server, client, sign-in and account screens, Google and GitHub, the
   pretend provider, the example app, and Hades using it. Runs entirely on one Mac.
2. **Teams.** Teams, roles, invite links, the team switcher, devices.
3. **Online and public.** HTTPS address, backups, Apple, email links, sign-in for Blood web apps with cookies,
   the outside review, then the first public version.

Part 1 starts with three small experiments, because everything rests on them: listening on a local port while
the window stays responsive, a screen drawn by a package that knows nothing of the app, and Blood's generated
API served and called on one Mac.

## 11. What the person must do

I cannot create these or see their secrets.

- Google: a Cloud project with a "Web application" client, because the accounts server receives the answer.
- GitHub: an OAuth app.
- Later: a web address, a place to run the server, and an Apple Developer account.

The pretend provider lets everything be built and tested before these exist.

## 12. Testing

- Core rules: every role and action, invites used twice or too late.
- The full flow without a network, through the pretend provider and Blood's loopback client.
- Attacks, each of which must fail: a code used twice, a code with the wrong secret, an attempt finished in
  another browser, an expired attempt, a changed address to return to, a known email from a new provider,
  removing another person's device, a removed device that asks again.
- No token, code or secret appears in any log, message or event.
- The example app builds outside this repository.
- Every screen is drawn in both looks and at both window sizes, and looked at.
- By hand: one real Google and one real GitHub sign-in.

## 13. Risks

| Risk | How it is handled |
|---|---|
| Blood is before version 1 and changes without notice | Pinned toolchain; each Charon version names the one it needs |
| Its web server and cryptography are unaudited | Caddy in front, `curl` for calls out, no passwords, outside review before public use |
| A mistake in a login kit hurts every app that uses it | Small core, attack tests, one flow for every provider |
| It delays the first real task with an AI model | Only part 1 comes before it, and Hades keeps working without an account |
