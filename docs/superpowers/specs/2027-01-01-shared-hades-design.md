# Several people in one Hades

- **Date:** 2027-01-01
- **Status:** approved on 2027-01-01. Nothing is built. It starts after the next release, which holds the Pi work.
- **Why:** Pi Roam lets several people connect to one Pi and work with its agents together. Hades should do the same, in Blood.
- **Changes:** [Live teammates](2026-12-25-hades-live-teammates-design.md), approved on 2026-12-25. Its rules about who may do what and what leaves a computer are used again here. Its central server is not.

## 1. What was read

- **Pi Roam's source**: `apps/roam` in `earendil-works/pi` at `3ae0194`, MIT licence. With its tests it is about 840,000 lines of TypeScript. Read closely: its documents on sessions, roles, sharing and addresses, and the code that shows who is here. Not read: most of the page, plugin and storage code.
- **The Pi Roam book**, the parts on roles, sign-in and sessions.
- **Hades**: the live teammates and team designs, what was built of them, and the code that is still here.

## 2. How Pi Roam does it

**One person runs it, the others join.** Pi Roam is a server on its owner's computer. The agents, files and keys stay there. Everyone else opens a web page. There is no account with a company.

- **Joining.** The owner makes an invite link with a role. The link can run out and can be limited to a number of uses. The newcomer opens it, types a name and is in. Each browser gets its own sign-in, the server keeps only a fingerprint of it, and the owner can end it.
- **Roles.** Viewer reads. Participant also writes to the agent and stops it. Editor also changes the model and settings. Admin also invites people.
- **One conversation for everyone.** Every message carries its sender's name, also for the agent. A message sent while the agent works either reaches it at its next step or waits until it is done.
- **Talking to each other.** With two people in a session, a message can go to the people instead of the agent. The agent acts only when someone asks it, and then hears what was said meanwhile.
- **Who is here.** Names of the people who have the session open. Nothing about it is stored.
- **Reaching it from outside.** Pi Roam leaves HTTPS to something in front of it: a tunnel, a web server, or the company's own relay, Radius.

**Its weak spot is safety.** Pi has no sandbox, and its security page says so. Someone who may write to the agent can make it run commands as the owner.

## 3. What Hades already has

| Piece | State |
|---|---|
| A log for each task that is only added to, from which every screen is drawn | In use. Sharing a task means sending this log |
| Names of who did what, in every log entry | In use |
| A sandbox for Hades' own agents | In use. Codex brings its own sandbox. OpenCode and Pi have none |
| Teams, roles, single-use invites, device sign-ins, a server in Blood | Built as `charon`, tested, still in the repository, not in the app since 2026-12-27 |
| Proof that a Blood server keeps 200 people up to date | Done on 2026-12-25: none missed an entry, the slowest took 41 ms |
| Sharing tasks between people | Never built |

The December design stopped because it needed a server that someone rents and looks after, with accounts and payment. Pi Roam's way needs none of that.

## 4. Approaches

1. **Your Hades is the host, others join with their Hades app. Recommended.** You press Share and send a link. Your computer runs the agents and keeps the only log. The others see it live, write to the agent and approve what you let them. No server to rent and no accounts. Your computer must be on, and everyone needs Hades installed.
2. **The same host, but others join in a web browser.** This is exactly Pi Roam's way, and it works on a phone. But Hades' screens are drawn by Blood as a native app, so a web page means building the interface a second time. Better as a small page later (part 4), once the host works.
3. **The December design: a central server, and every person's agents on their own computer.** Work goes on when someone is offline, and everyone uses their own plan. It needs a rented server, accounts, handing tasks over between computers, and a security review. It can still come later, because it uses the same log and the same rules.

## 5. What you will see

**The host** opens a project's menu and chooses **Share this project**:

```
Share "blog"
  Anyone who joins can see this project's tasks, code changes and agent
  conversations. Hades removes the keys it knows, but it can't find every secret.

  Ines     Can approve        here now        [Change] [Remove]
  Sam      Can send messages  last seen 14:10 [Change] [Remove]

  Invite someone   [Can send messages v]   [Copy link]
  Links work once and for 7 days.

  Sharing is on at https://your-address        [Stop sharing]
```

**The guest** pastes the link into **Join a shared project**, types a name, and the project appears beside their own with the host's name on it. Tasks look as they always do. Buttons they may not use are not shown.

## 6. Who may do what

| Act | Viewer | Can send messages | Can approve | Host |
|---|---|---|---|---|
| See tasks, conversations, changes, tests and pictures | Yes | Yes | Yes | Yes |
| Write to the agent, talk to the others | No | Yes | Yes | Yes |
| Start a task, stop or resume it | No | Yes | Yes | Yes |
| Approve or send back a spec or a merge | No | No | Yes | Yes |
| Allow the network, install packages, run the app, use the Terminal, edit files by hand | No | No | No | Yes |
| Change models, keys, limits and settings, invite people | No | No | No | Yes |

- **What touches the host's computer outside the sandbox is decided only by the host.** No role changes that.
- The rules are one function in `hades.core`. The host's Hades asks it for everything a guest sends. The screens ask it too, but hiding a button protects nothing by itself.
- An approval names the commit the person saw. If the task has moved on, it is refused and they are told why.

**Guests and outside programs.** A guest's words reach an agent on the host's computer. Hades' own agents and Codex work in a sandbox. OpenCode and Pi don't: while they build, they can reach every file the host can. So in a task that runs with OpenCode or Pi, guests can watch and approve, but they can't write to the agent, start the task or send it back with words of their own. The host can allow this for one person, after a plain warning. Running OpenCode and Pi inside Hades' sandbox would remove this limit. It is worth its own design, also for people who work alone.

## 7. How it works

- **The host is the only writer.** Guests send **asks**: "a message for the agent", "approve this", "stop". The host checks each one and writes it to its log under that person's name. So two versions never have to be merged, and today's engine does not change.
- **Receiving** is one request that stays open. It names the last entry the guest has, so after a break nothing is missed or doubled. This is the way tested in December.
- **What the agent is writing right now** and **who is here** are passed on and never stored.
- **Code changes** are sent as the same differences the host's own screen shows. A guest needs no copy of the repository.
- **Messages to people** are a new log entry. The agent gets them with the next message someone sends it, marked with names.

| Piece | Job |
|---|---|
| `hades.core` | Roles and what an ask becomes |
| `hades.share` (new) | The host's server, the guest's connection, invites and sign-ins |
| `hades.app` | The Share window, joining, names and who is here |

Invites, secrets and limits for each address come from `charon`, where that code exists and has tests. Charon's Google and GitHub sign-in is not needed: the link is the proof, as in Pi Roam.

## 8. Safety

- Sharing is off until the host turns it on, for one project at a time.
- **The server listens only on this computer.** To let others in, the host uses an address that encrypts: a private network such as Tailscale, a tunnel such as Cloudflare's, or their own web server with HTTPS. Hades explains the choices and checks that the address works. It never sends anything over plain HTTP to another computer, because Blood's own encryption has not been reviewed from outside.
- An invite is 32 random bytes, works once and for 7 days. The server keeps only fingerprints of invites and sign-ins. The guest's sign-in is kept in their computer's key storage.
- Everything sent passes one cleaning function: known keys are taken out, and the names of the host's folders become `{project}` and `~`.
- Removing someone ends their connection at once. What they already saw can't be taken back.
- Guests never receive the host's keys or sign-ins.
- **Before people you don't know may join, someone outside should review the security.** Until then it is for people you trust.

**Your AI plan.** Guests' tasks run on the host's computer with the host's plan and count towards the host's daily limit. Many plans are meant for one person. Hades says this once when sharing starts and recommends an API key for shared projects.

## 9. Order of work

Each part ends with something that works, and gets its own plan.

1. **Watch.** Share a project, invite, join, and follow tasks live as a Viewer. *Works when* a second Hades follows a task from Spec to Merge, and a broken connection loses nothing.
2. **Take part.** Messages to the agent, starting and stopping tasks, approvals, and all roles. *Works when* a guest's approval merges a task on the host's computer, and everything above a role is refused.
3. **Together.** Who is here, messages between people, unread marks. *Works when* two people see each other come and go within a second.
4. **A small web page** for phones: read, write to the agent, approve. It gets its own design first.

**Before part 1, two short tries:** `charon`'s server running inside the Hades app on Mac, Windows and Linux, and a guest connected through Tailscale and through a Cloudflare tunnel.

This comes after part 2 of [the Pi work](2027-01-01-pi-ideas-in-hades-design.md), because both change the engine's log and conversations. A shared task that stops halfway would annoy several people instead of one.

## 10. Tests

- Every act with every role, from the table in section 6.
- Two copies of Hades on one computer with their own data folders and a stand-in model, so no tokens are used.
- Each of these must be refused: an approval by someone who may only send messages, a used or expired invite, anything after removal, a project that is not shared, an approval of a commit that has moved on, allowing the network from a guest's computer, and a guest's message to an OpenCode or Pi task that the host did not allow.
- The connection breaks during a build, an approval and a merge. Afterwards both sides show the same log.
- No key, home folder or user name reaches the guest, in a run where an agent prints all three.

**Not in this design:** payment, a hosted service, agents on guests' computers, two people typing in one file, Pi Roam's plugins and workspaces.

## 11. Decided on 2027-01-01

1. **The host's computer runs the agents**, as in Pi Roam. This replaces the December choice of each person's own computer.
2. **Guests use the Hades app first.** A small web page comes later.
3. **Guests who can send messages may start tasks.** They use the host's AI plan.
4. **Guests may write to OpenCode and Pi only if the host allows that person**, after a warning.
