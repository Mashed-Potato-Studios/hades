# Charon Part 2: Teams, invites and devices

> **For agentic workers:** you get one task from this plan. Read "Rules for every worker", "The contract" and your own task. The design is `docs/superpowers/specs/2026-12-24-charon-part-2-teams-design.md`. It is binding.

**Goal:** People make teams, invite others with a link that works once, manage roles, and see and end their own devices.

**Architecture:** One contract task fixes every shared type. Then three workers build the server, the client and the screens at the same time, each in its own worktree and in its own files. One task joins them and puts them into Hades. The orchestrator reviews and tests each result before it is merged.

**Tech stack:** Blood 0.0.21, `http`, `sql`, `ui`, `ui.desktop`. No new dependency.

## Threads

| Task | Worker | Runs | Files it may change |
|---|---|---|---|
| 1 Contract | Sonnet | First, alone | See task 1 |
| 2 Server | Sonnet | Beside 3 and 4 | `charon/server/{teams,team_store,devices}.blood`, `charon/testing/team_tests.blood` |
| 3 Client | Sonnet | Beside 2 and 4 | `charon/client/{pages,team_worker}.blood`, `charon/client/team_client_tests.blood` |
| 4 Screens | DeepSeek | Beside 2 and 3 | `charon/ui/{pages,devices,team,join,words,account}.blood`, `charon/ui/{ui_tests,team_ui_tests}.blood`, `charon/example/pictures.blood` |
| 5 Join and Hades | Sonnet | After 2, 3 and 4 | `charon/example/{app,robot,server}.blood`, `charon/README.md`, `pkg/app/*`, `docs/accounts.md` |
| 6 Reviews | Two reviewers | After 5 | None, they only report |

## Rules for every worker

- Work only in the folder you are given, and change only the files your task names. If you need a change elsewhere, stop and say so in your report.
- Run `export PATH="$HOME/.blood/bin:$PATH"` first. `blood check PACKAGE`, `blood test PACKAGE`, `blood lint PACKAGE`, `blood show NAME` (the source of any definition, also Blood's own). The guides are in `~/.cache/blood-src/blood/docs/guide`. Never search all of `~/.cache/blood-src`, it is huge. Never run two `blood build` at once.
- Tests first: write them, see them fail, then write the code. Copy the style of the tests that are there. Functions under 50 lines, files under 400. Comments say why, in plain English, like the ones that are there.
- Never touch the real Keychain, the real clipboard, the real browser or a real provider. Tests use the stand-ins that exist.
- No secret in a log, an error, an event or a program argument. Every SQL value is a parameter.
- Do not weaken or delete a test that is there. No new dependency. No abstraction the task does not ask for.
- The disk is small: make no copies of the project, and delete what you put into `/tmp`.
- Finish only when check, test and lint of your packages are clean. Commit on your branch with the message in your task and no attribution line. Do not push, merge or stash.
- Report: what you built, the last line of each check, test and lint, the commit ID, and everything you left out or are unsure about.

Lessons about Blood: a closure cannot be kept in a `let`; `for x in list` borrows, so `.clone()` what you keep; `if (xs.any { … }) {` needs the parentheses; name every variant of an error enum you catch; `priv` methods are not visible in other files, plain `priv fn` are; an update of a struct is `T { field: new, ..old }`; a literal `$` in a string is `$$`.

## The contract

### `charon/core/teams.blood` (new, with `teams_tests.blood`)

```blood
@derive(Copy, Eq, Show, std.Json)
pub enum Role { Owner, Admin, Member }

/// What someone wants to do in a team. `role` is the role of the invite or of the other person.
@derive(Copy, Eq, Show)
pub enum Act { See, Rename, Invite { role: Role }, DropInvite { role: Role }, Remove { role: Role }, SetRole, HandOver, Leave, Delete }

/// The table in section 2 of the design. The server asks this for every call, the screens for every control.
pub fn may(who: Role, act: Act) -> bool

@derive(Eq, Show, std.Json)
pub struct Team { pub id: str, pub name: str }
/// A team, and what the person asking is in it.
@derive(Eq, Show, std.Json)
pub struct Mine { pub team: Team, pub role: Role }
@derive(Eq, Show, std.Json)
pub struct Member { pub person: Person, pub role: Role, pub since_ms: i64 }
/// `by` is the name of the person who made it.
@derive(Eq, Show, std.Json)
pub struct OpenInvite { pub id: str, pub role: Role, pub by: str, pub until_ms: i64 }
@derive(Eq, Show, std.Json)
pub struct TeamView { pub mine: Mine, pub members: Vec<Member>, pub invites: Vec<OpenInvite> }
/// What an invite says before someone agrees to it.
@derive(Eq, Show, std.Json)
pub struct Invitation { pub team: str, pub by: str, pub role: Role }
@derive(Eq, Show, std.Json)
pub struct Device { pub id: str, pub name: str, pub here: bool, pub begun_ms: i64, pub used_ms: i64 }

pub const INVITE_MS: i64 = 604_800_000
pub const TEAM_NAME_LONGEST: u64 = 60
pub const MOST_TEAMS: i64 = 20
pub const MOST_MEMBERS: i64 = 200
pub const MOST_INVITES: i64 = 50

/// A team's name made safe with `one_line`, or `None` if nothing is left.
pub fn team_name(text: str) -> Option<str>
/// The link for an invite, and the secret in a pasted link. Only a link of this very server counts, with
/// spaces around it allowed.
pub fn invite_link(server: str, secret: str) -> str
pub fn invite_secret(server: str, link: str) -> Option<str>
```

### `charon/api/api.blood`

`Problem` gains `NotAllowed` (403) and `NotThere` (404: no such team, or not yours; a stranger must not learn which).

```blood
@derive(Eq, std.Json)
pub struct Devices { pub list: Vec<charon.core.Device> }
@derive(Eq, std.Json)
pub struct Teams { pub list: Vec<charon.core.Mine> }
@derive(Eq, std.Json)
pub struct NewTeam { pub name: str }
@derive(Eq, std.Json)
pub struct NewInvite { pub role: charon.core.Role }
/// The link holds the secret. It is given out once and kept nowhere.
@derive(Eq, std.Json)
pub struct Invited { pub link: str, pub until_ms: i64 }
@derive(Eq, std.Json)
pub struct InviteSecret { pub secret: str }
/// One change to a team. `person` and `invite` are IDs.
@derive(Eq, std.Json)
pub enum Change { Rename { name: str }, SetRole { person: str, role: charon.core.Role }, HandOver { person: str }, Remove { person: str }, DropInvite { invite: str } }
```

New calls of `Accounts`. Each but `join` has `@http.headers(session: "Authorization")` and `session: Option<str>` first, and `fails { Problem }`.

| Call | Address | Gives |
|---|---|---|
| `devices(session)` | GET `/v1/devices` | `Devices` |
| `end_device(session, id: str)` | DELETE `/v1/devices/{id}` | nothing |
| `teams(session)` | GET `/v1/teams` | `Teams` |
| `make_team(session, t: NewTeam)` | POST `/v1/teams` | `charon.core.Mine` |
| `team(session, id: str)` | GET `/v1/teams/{id}` | `charon.core.TeamView` |
| `change_team(session, id: str, c: Change)` | POST `/v1/teams/{id}/changes` | `charon.core.TeamView` |
| `delete_team(session, id: str)` | DELETE `/v1/teams/{id}` | nothing |
| `leave_team(session, id: str)` | DELETE `/v1/teams/{id}/me` | nothing |
| `invite(session, id: str, i: NewInvite)` | POST `/v1/teams/{id}/invites` | `Invited` |
| `look_at_invite(session, s: InviteSecret)` | POST `/v1/invites/look` | `charon.core.Invitation` |
| `accept_invite(session, s: InviteSecret)` | POST `/v1/invites/accept` | `charon.core.Mine` |
| `join(secret: str)` | GET `/v1/join/{secret}`, `public: true` | `http.Response`: a page made with `charon.api.page`, the same for every secret |

Answers: 400 a name or secret that cannot be right, or changing one's own role; 401 no session; 403 a member without the role, and an owner who leaves; 404 as above, and a person, invite or device that is not there; 410 a dead invite; 429 a limit of section 6.

### `charon/client`

In `auth.blood`: `Msg` gains `Team(TeamMsg)`, `Ask` gains `Team(TeamAsk)`. `Shown` gains the first block of fields below, `Auth` the second. In `pages.blood` (new):

```blood
@derive(Copy, Eq, Show)
pub enum Page { Closed, Devices, Team, NewTeam, Join }

/// Why a page could not do what was asked. Words for each are in `charon.ui.Words`.
@derive(Copy, Eq, Show)
pub enum Refusal { NotAllowed, NotThere, DeadInvite, BadLink, BadName, Full, NoServer, NoCopy }

@derive(Eq, Show)
pub enum TeamAsk {
    Clear, LoadDevices, LoadTeam, PickTeam { team: str }, MakeTeam { name: str }, Rename { name: str }
    Invite { role: charon.core.Role }, CopyLink, DropInvite { invite: str }, SetRole { person: str, role: charon.core.Role }
    HandOver { person: str }, Remove { person: str }, Leave, Delete, LookAtInvite { link: str }, Accept { link: str }, EndDevice { device: str }
}

@derive(Eq, Show)
pub enum TeamMsg { Open { page: Page }, Close, Draft { text: str }, InviteAs { role: charon.core.Role }, Do { ask: TeamAsk }, Yes, No }

// In `Shown`:
    pub teams: Vec<charon.core.Mine> = []
    /// The current team, as last seen. The thread remembers which one it is for the next start.
    pub team: Option<charon.core.TeamView> = .None
    pub devices: Vec<charon.core.Device> = []
    /// What the pasted invite says.
    pub invitation: Option<charon.core.Invitation> = .None
    /// The link that was just made, or empty. It is forgotten when the page closes.
    pub link: str = ""
    pub copied: bool = false
    /// A page's wish is under way.
    pub busy: bool = false
    pub refusal: Option<Refusal> = .None
    /// Rises each time the person entered a team, so the window can go there.
    pub arrived: u64 = 0
    /// When this was told, to say how long ago something was.
    pub now_ms: i64 = 0

// In `Auth`:
    pub page: Page = .Closed
    pub draft: str = ""
    pub invite_as: charon.core.Role = .Member
    /// A question that waits for Yes or No.
    pub sure: Option<TeamAsk> = .None
```

What the window does with a `TeamMsg` (`Auth.team_wish(mut a, m: TeamMsg) -> Option<Ask>` in `pages.blood`, called from `wish`):

- `Open`: sets `page`, empties `draft`, `sure`, `shown.refusal`, `shown.invitation`, `shown.link`, `shown.copied`, closes the menu. `Devices` sends `LoadDevices` and `Team` sends `LoadTeam`, both without setting `busy`. `NewTeam` and `Join` send `Clear`.
- `Close`: `page = .Closed`, empties the same and sends `Clear`: the thread has its own copy of an invite link, and would bring it back.
- `Do`: nothing while `shown.busy`, while `shown.waiting` is not empty, or while `shown.offline`. `HandOver`, `Remove`, `Leave` and `Delete` go into `sure`. All others set `shown.busy`, empty `shown.refusal`, and are sent.
- `Yes` sends what is in `sure` the same way. `No` empties it.
- `Draft` also empties `shown.invitation` and `shown.refusal`, because they were about the old text. If there was an invitation it sends `Clear`.
- `SignOut` closes the page.
- `take_news`: when `arrived` rose and the page is `NewTeam` or `Join`, the page becomes `Team` and `draft` empty.

In `browser.blood` beside `Browser`: `pub service Clipboard { fn put(text: str) fails { ClipboardError }; }`, `pub enum ClipboardError { Failed }`, and `pub layer MacClipboard: Clipboard needs { std.sys.Process }`, which gives the text to `/usr/bin/pbcopy` through standard input, as `MacBrowser` does. `Working` includes `Clipboard`. `run` provides `MacClipboard`.

### `charon/ui`

```blood
/// Which lines the account menu has besides the accounts and signing out.
@derive(Copy, Eq, Show)
pub struct MenuLines { pub team: bool = true, pub devices: bool = true }

pub fn account_menu<Msg>(mut v: ui.View<Msg>, a: charon.client.Auth, w: Words, l: Look, lines: MenuLines, top: f32, right: f32, to: |move charon.client.Msg| -> Msg)

/// The page that is open, over everything. Draw it after `account_menu`, in a stack as large as the window.
pub fn pages<Msg>(mut v: ui.View<Msg>, a: charon.client.Auth, w: Words, l: Look, to: |move charon.client.Msg| -> Msg)
```

## Tasks

### Task 1: Contract

- [x] All types, constants and signatures above, exactly. `charon/core/teams.blood` with real code and tests: every role with every act, names, links.
- [x] `charon.server.Live` has an arm for each new call. Each calls a `priv fn` of the same purpose in the new `charon/server/teams.blood` or `devices.blood`, whose body is only `.Err(.Broken)` for now. `open_store` also runs `open_team_store()?` from the new `team_store.blood`, which is empty for now. Errors of the database go through `broken`, as in the arms that are there.
- [x] `join` is real already: the same page for every secret, and it uses nothing.
- [x] `charon/client/pages.blood` is complete, with tests for every rule in the list above. `Worker.team_ask(mut k: Worker, ask: TeamAsk)` in the new `team_worker.blood` only sets `busy = false` and `refusal = NoServer` for now, and `work` calls it. The loop in `listen.blood` ignores `.Team(_)`.
- [x] `charon/ui`: `account_menu` takes `lines`, `pages` draws nothing yet, `Words.refuse(r: Refusal) -> str` has a sentence for each refusal. Callers in `charon/example` and `pkg/app` are changed just enough to compile, and provide `MacClipboard` or a stand-in where `Working` is needed.
- [x] Every test of `charon/*` and `pkg/app` still passes.
- [x] Commit: `feat: add the shared types and calls for Charon's teams`

### What task 1 left for the others

- The stubs in `teams.blood` and `devices.blood` call `open_team_store()?` only to keep lint quiet. Remove those calls: `open_store` does it once.
- `Worker.team_ask` clears the page for `Clear` and the two loads already. `Worker.look_at_teams` may gain `needs { http.Call, ui.desktop.CredentialHost }` and nothing else, because `look` calls it. `Worker.api`, `session`, `save` and `forget` can be used from `team_worker.blood`.
- `account_menu` takes `lines` and does not use it yet. `pages` draws nothing yet. `Words.refuse` is done.

### Task 2: Server

- [x] `team_store.blood`: tables `teams(id, name, made_ms)`, `members(team_id, person_id, role, since_ms)` with one row for each person and team and a unique index that allows one owner for each team, `invites(id, print, team_id, role, by_person, made_ms)`. Only `CREATE ... IF NOT EXISTS`: a database from part 1 must open unchanged.
- [x] `teams.blood` and `devices.blood` do sections 2 to 6 of the design. Each call finds the session's person first, then the role, then asks `may`. A call that reads and then writes does both inside one `sql.tx_write`.
- [x] An invite is claimed with one `DELETE ... RETURNING` inside the transaction that adds the member. If its maker may no longer make it, the invite is gone and the answer is 410. Someone already in the team uses nothing up.
- [x] A device's ID is the first 22 characters of `fingerprint("device " + print)`. It needs no new column.
- [x] Old invites are removed in `forget_old`'s manner when an invite is made or used.
- [x] Every event in section 5 goes through `note`, with the team's ID in the place of `way`.
- [x] `charon/testing/team_tests.blood`: every line of section 8 that is about the server, through the real API as `server_tests.blood` does it, with Maya, Tomás and Eve.
- [x] Commit: `feat: add teams, invites and devices to Charon's server`

### Task 3: Client

- [x] `team_worker.blood` does every `TeamAsk` with the calls of the contract. After each change it asks for the team again, unless the answer already was the new `TeamView`.
- [x] What the server refuses becomes a `Refusal`: 400 `BadName` or `BadLink`, 403 `NotAllowed`, 404 `NotThere`, 410 `DeadInvite`, 429 `Full`, anything else `NoServer`. 401 ends the session exactly as `look` does.
- [x] The current team's ID is kept in `Kept` as `team: str = ""`. An entry from part 1 is still read. A team that is gone or was left makes the first other team the current one, or none.
- [x] `look` also asks for the teams and the current team, and never drops them only because the server does not answer.
- [x] `LookAtInvite` and `Accept` refuse a link that is not of this server with `BadLink`, without a call. The secret goes only into the body.
- [x] `CopyLink` puts `shown.link` on the clipboard and sets `copied`, or `NoCopy`.
- [x] `team_client_tests.blood`: the server is being built at the same time, so test against a small stand-in layer for `charon.api.Accounts` that answers from fixed values and writes down what it was asked. Test every ask, every refusal, a restart that remembers the team, being removed from the current team, and a session that ends during a page's wish.
- [x] Commit: `feat: let Charon's client manage teams and devices`

### Task 4: Screens

- [x] `pages.blood` (the frame, the closing and the question), `devices.blood`, `team.blood`, `join.blood` do section 7 of the design. Copy the way `account.blood` covers the window, closes with Escape and draws its panel. The panel is 460 wide, at most the window's height less 80, and its content scrolls when it is longer.
- [x] Only colours and type of `Look`, only sentences of `Words`. Red (`alert`) is for problems and for nothing else. No icon without a name for screen readers.
- [x] A control is drawn only if `charon.core.may` allows it. While `offline`, controls that change something are not drawn, and the page says why. While `busy` they stay and wait, so the page does not jump.
- [x] Ages are words: "Active now" for this device, else "Last used today", "yesterday", "5 days ago". Invites: "Ends today", "in 5 days". They come from `shown.now_ms`.
- [x] `team_ui_tests.blood` in the manner of `ui_tests.blood`: what each control sends and says, for each role; that every sentence is there; that at 900 x 600 nothing leaves the window, with 1 and with 40 members (`Scene.rect_of`).
- [x] New scenes in `pictures.blood`: `devices`, `team`, `teamadmin`, `teammember`, `manymembers`, `invitelink`, `newteam`, `join`, `invitation`, `sure`, `refused`, `offlineteam`.
- [x] Commit: `feat: add Charon's screens for teams and devices`

### Task 5: Join and Hades

- [x] The example app draws `pages`. The robot signs in two people with two clients: Maya makes a team and invites, Tomás looks and joins, Maya sees him, removes him, and his next call is refused. `charon/check.sh` runs it.
- [x] Hades draws `charon.ui.pages` with its own look over everything but the dialogs, and provides `MacClipboard`. New gallery scenes `team` and `devices`. Refusals and pages do not disturb the line.
- [x] README: the new parts, and that teammates on other machines need part 3.
- [x] Commit: `feat: use Charon's teams and devices in Hades`

### Task 6: Reviews

- [x] Two people who accept one invite at the same moment, on two real connections to one database file, leave one new member. Task 2 only tested one after the other.
- [ ] Small things the reviews of tasks 3 and 4 left: a page that closes while the browser fails to reopen keeps its old link until the wait ends; a name or address cut with an ellipsis should still be read out whole; the account menu says "Switch or manage" to a person with no team; a page left open when a session ends is there again at the next sign-in (fixed only in Hades so far, belongs in `Auth.take_news`); `check.sh` should stop with a clear sentence if port 4400 or 4401 is taken.
- [ ] A security review and a code review, then fixes with a test for each fault, then every test without cache, lint, `charon/check.sh`, the pictures and the start cases.
- [ ] Tick this plan, write what was not verified, and merge into `main` if the user agrees.

### Found by the reviews, for part 3

These do no harm while the server runs on 127.0.0.1 for one person. Before it goes on the internet, each needs an answer in part 3's design:

- Signed-in calls have no rate limit: making and deleting teams, renaming, inviting. `events` and the sessions of one person grow without end.
- The limit of 200 sign-ins under way counts for everybody together, so one stranger could block all others.
- A stolen session can connect the thief's own provider to the account, and there is no way to disconnect one. Connecting should ask for a fresh sign-in.
- With several server processes, a device that is signed out in the middle of connecting a provider could still finish. The starting session has to be checked again inside the transaction.
- A team can be handed to somebody who did not agree to own it.
- `events` does not say who was removed or got a role.
- Every Hades device has the same name in the list. It should name the computer.
