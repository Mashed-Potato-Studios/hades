# Live teammates

- **Date:** 2026-12-25
- **Status:** approved by the person on 2026-12-25. Experiments done, part 1 planned

Several people and their AI teammates work in one project and see each other's work as it happens.

## 1. Decided with the person

| Question | Answer |
|---|---|
| Where do AI teammates work? | On the computer of the person who has the task, with that person's keys and tokens |
| What does a teammate see? | Everything, live, in projects that were shared on purpose |
| Who approves a spec or a merge? | Who started the task, and the team's owner and admins. Never an AI teammate |
| What if that person goes offline? | The task waits. A teammate can take it over |
| Who runs the server? | One Hades service that the app connects to by itself. A team pays to use it, or connects its own server |

Working alone stays free of all this: no account, no server, nothing sent.

**Not in this design:** prices and payment (own design before strangers can join), phones, chat apart from a
task, pull requests, agents that run on the server, Windows and Linux versions of the app, two people typing in
one file. Payment is only prepared for: the service keeps a list of teams that may share, and at first that list
holds the person's own team.

## 2. The idea: one computer writes, the others watch

Every task already has a log that is only added to, and everything on screen is made from it. So sharing a task
means giving others a copy of its log.

- At any moment **one computer has the task**. Only it runs the task's agents and only it writes the task's log.
- The service, called the **hub**, numbers and keeps the copy and sends it to the others.
- Everyone else sends **asks**: "approve this spec", "a message for the agent", "stop". The hub checks that the
  person may do it and hands the ask to the computer that has the task. That computer records it as today, in
  the name of the person who asked.

So there are never two versions to bring together, the rules in `hades.core` stay as they are, and the computer
that has the task goes on working when the connection breaks.

*Rejected:* every computer writes and the versions are merged later (approvals could contradict each other), and
the hub writes everything (nobody could work without a connection).

## 3. Projects

- **Share this project** is in the project's menu, for people signed in and in a team. Hades first says what will
  be sent, to whom, and that Hades can only take out keys it knows.
- A project can be shared when it is a Git repository with a remote address the team can reach. The hub keeps
  the project's name, its remote address without any login in it, and its base branch.
- Only tasks made **after** sharing are shared. Older ones stay on the computer, because their logs may hold
  things nobody meant to send. Every new task in a shared project is shared.
- A teammate sees shared projects of the team in the menu for opening a project. They point it to their own
  folder of that repository, or let Hades clone it into one they choose. Hades checks that the remote matches.
- Hades uses the Git login that is already on the computer. It never asks for one, stores one or sends one.
  Being in the team gives no access on GitHub. If Git refuses, Hades says so in plain words.
- The person who shared a project, or the owner or an admin, can stop sharing it. The hub deletes its copy.

## 4. Who may do what

| Act | Has the task | Started it | Owner, admin | Member |
|---|---|---|---|---|
| See it, live | Yes | Yes | Yes | Yes |
| Send its agent a message | Yes | Yes | Yes | Yes |
| Approve or send back a spec, a goal's parts, or a merge | Yes | Yes | Yes | No |
| Stop, resume, cancel, reopen, change who builds | Yes | Yes | Yes | No |
| Take it over, or hand it to someone who accepts | Hand over | Yes | Yes | No |
| Allow the network or this computer's address, install packages, run the app, type in its files or Terminal | Yes | No | No | No |

- **What touches a computer is decided only by the person sitting at it.** That is the last line, and no role
  changes it.
- Someone who has taken a task over may approve it, or a task would stand still while its starter is away. The
  starter may still approve too.
- A message from someone else reaches the agent with that person's name. The agent stays in the same sandbox
  with the same rules.
- The rules are one pure function in `hades.core`. The hub asks it for every ask, the computer that has the task
  asks it again, and the screens ask it for every button.
- An approval names what the person saw: the task's number of events, and the commit for a merge. If the task has
  moved on, it is refused and the person is told. Of two decisions at once the first counts.
- The hub gives each accepted ask a number. An entry in the log in someone else's name must carry one, so the
  computer that has the task cannot invent an approval by a teammate.

## 5. Offline, taking over and handing over

- A computer is **here** while its connection is open, and gone 45 seconds after it was last heard. Its tasks then
  say "Waiting for Sam's computer". An ask for it is kept and delivered when it is back.
- The computer that is cut off keeps working. It keeps what it writes, and sends it when the connection is back.
  **Only a merge needs the connection.**
- Each time a task changes hands, its **turn** goes up by one. The hub takes entries only from the current turn.
- After every commit Hades pushes the task's branch to the remote as `hades/{task}.turn{n}`. Each turn has its own branch, so a
  computer that does not know yet that its turn is over cannot disturb the next one.
- **Continue on my computer:** if the other computer is gone, this works at once. If it is here, its person is asked
  first. Before it happens Hades says what is lost: everything after the last pushed commit, with its time.
- **Hand to…** asks the chosen teammate, who must accept, because their tokens are used from then on.
- When the first computer comes back it learns that the turn is over, stops its agent, and shows the hub's log.
  What it had not sent is put aside on that computer, together with its folder. Nothing is deleted, and the
  person is told once where it is.
- Before a merge is pushed, the computer asks the hub whether it still has the turn. If not, it does not merge.
- The new computer uses its own person's AI teammates, models and limits. The daily limit does not stop a task
  that has begun, and each person's daily count holds only the tokens used on their own computer.
- A goal belongs to one computer, and its parts start there. A single part can be handed over. The goal's
  computer sees when that part is merged and starts what waited for it.

## 6. Git

- A shared task starts from the newest commit of the base branch **at the remote**. Hades fetches first.
- A merge brings in the remote's base branch, tests again if it moved, as today, and pushes without force. If
  someone else was quicker, Git refuses, and Hades starts that step again.
- The person's own copy of the base branch moves forward only where that is safe today: never over uncommitted work.
- If the remote does not allow pushing to the base branch, the task stops at Merge with that sentence. Its branch
  is at the remote, so a person can open a pull request.
- Branches of finished and cancelled tasks stay at the remote until someone removes them.

## 7. Seeing each other

- **Real people are round, AI teammates have the AI mark**, as decided. A teammate's AI teammates are named with
  their person: "Ines, with Sam".
- People stand where they are, like AI teammates do today: project tab, task, tool, and the file they look at.
- The hub learns: here or not, project, task, tool, and the file's name inside the project. It never learns what is
  typed, what is in a Terminal, or which web address is open.
- Where people are, and the text an agent is just writing, are passed on and forgotten. They are never stored.
- What is sent about places goes out only when it changes, and at most twice a second.
- The conversation, steps, spec, tests and pictures come from the log. **Change** and **Files** come from Git: the
  teammate's own copy fetches the task's branch, so they show the last commit. Edits before a commit are
  seen as steps. Pictures of pages are sent to the hub, up to 2 MB each.
- The task list gains one line: whose computer has the task. A filter shows only one's own.

## 8. What leaves a computer

Before anything is sent, one function goes over it, and nothing can be sent that did not pass it:

1. Every key Hades stores is taken out, also those no agent uses, as in the log today.
2. The project's folder, the task's folder and the home folder become `{project}`, `{task}` and `~`, so no name of
   a computer's user is sent. The repository's path in a log entry becomes the project's ID.
3. Text that looks like a well-known kind of key or a private key block is taken out too.

It cannot find every secret. The warning at sharing says so.

The connection is HTTPS. The hub keeps logs and pictures readable for itself, so whoever runs it can read them.
Encryption that keeps the hub out was looked at and left out: Blood's cryptography is unaudited, and home-made
key handling would only look safe. The words on screen and the privacy terms must say this plainly.

Someone removed from a team is cut off within 5 seconds and gets nothing more. What is already on their computer
cannot be taken back. Their tasks wait and can be taken over. Hades reminds the owner to remove them on GitHub too.

## 9. The hub

One program, `hades.server`, holds the accounts server that exists (Charon) and the hub. Caddy stands in front and
does HTTPS. Each has its own SQLite file.

| Piece | Job | Knows nothing of |
|---|---|---|
| `hades.core` | Who may do what, turns, what an ask becomes | Network, files |
| `hades.hub` | Calls, storage, limits, passing on | Windows, agents, Git |
| `hades.link` | On the computer: sends new entries and asks, receives, keeps the copy | Drawing |
| `hades.app` | Shows it | How it travels |

The hub keeps: projects, tasks (who started it, who has it, which turn), entries (task, number, turn, text), asks
(who, what, when, accepted or not) and pictures. For who a person is and what their role is, it asks Charon at every
call.

**The way of a change:** the engine writes to the local log as today. The link thread looks for entries the hub has
not confirmed, cleans them (section 8) and sends them in order. The hub checks turn and number, stores, and passes
them on. A teammate's link writes them to its local copy, and the desk finds them at its next look, as if they had
been written there. A second sending of the same entry changes nothing.

**Receiving** is one request that stays open (server-sent events). It names the last entry the computer has, so after
a break nothing is missed or doubled. All requests go through the system's `curl`, as for Charon.

**The local log** gets a second table for shared tasks, with the hub's number as the order. Tasks that are not shared
do not change, and old data folders open as before.

**Who a person is:** in a shared task the log names people by their account, not by their computer as in tasks that
are not shared. Names and pictures come from Charon and are not in the log.

**Which server** is one setting, "Hades service" or an address of one's own. Each server has its own sign-in.

**Limits at first:** 200 people connected, 10 shared projects a team, 256 KB an entry, 50 MB a day a team. The real goal
of 2026-12-25 wrote 0.2 MB, so this is far above normal use. Someone who sends too much is slowed, not cut off.

**When things fail**

| What | What the person sees |
|---|---|
| No connection | A small "Offline, your tasks go on" and buttons of others' tasks are off |
| The hub is full, broken or being updated | The same. Everything is sent later |
| The app is too old for the hub | "Update Hades to work with your team." Own tasks go on |
| An ask is refused | One sentence with the reason, in the task |
| Git refuses | Git's reason, and what to do |

## 10. Order of work

Each part ends with something that works and gets its own plan. Three experiments come first, because everything
rests on them.

**Experiments.** (a) Build the accounts server for Linux and run it there. Blood lists Linux as supported, and the
first try from this Mac failed for missing system files. (b) 200 open connections to a Blood server, each getting an
entry within a second through `curl`. If that fails, the app asks again every second instead, with the same calls.
(c) A log copied entry by entry gives exactly the same task as the original.

**Results, 2026-12-25: all three hold.** (a) The server builds on this Mac as one file for Linux, ARM and Intel, and a
whole sign-in ran there. (b) 200 connections behind Caddy: none missed an entry, the slowest took 41 ms, so asking every
second is not needed. (c) 354 entries of the real goal, copied one by one and each sent twice, gave the same task after
every entry. The numbers are in the plan for part 1, `docs/superpowers/plans/2026-12-25-live-teammates-part-1-get-online.md`.

1. **Get online.** `hades.server` for Linux with HTTPS, backups each night and a tried restore, limits for each
   address, a page that says which device is signing in, and the setting for the server. Everything is built and
   tried on this Mac first; renting the server is the last step. *Works when* two people on two computers are in one
   team.
2. **Share the work.** Sharing a project, the link, the local copy, cleaning, Git from the remote, watching a task live.
   *Works when* a teammate watches a task from Spec to Merge.
3. **Decide together.** Asks, the table of section 4, taking over and handing over. *Works when* one person approves
   another's merge, and a task is finished on a second computer.
4. **See each other.** Places of people, live text, whose computer has what. *Works when* two people see each other
   move within a second.

Seeing each other was to come second. It now comes last, because places only mean something once tasks are shared.

**Before strangers may join:** the outside security review, privacy terms, deleting one's data and account, and payment.

## 11. Tests

- Rules: every act with every role, from the table in section 4.
- Two copies of Hades on this Mac with their own data folders, the hub, the pretend sign-in and a shared bare
  repository. A stand-in model does the work, so nobody's tokens are used.
- Each of these must fail: a member approving; an entry from an old turn; an approval in a teammate's name without
  their ask; an approval of a state that has moved on; reading a project of another team; anything after removal
  from the team; allowing the network on someone else's computer.
- The connection breaks in the middle of a build, an approval and a merge. Afterwards both logs are the same,
  entry by entry.
- A take-over while the first computer still works without a connection. Only one merge reaches the base branch.
- No stored key, home folder or user name in the hub's database, after a run in which an agent prints all three.
- Two people merge at the same moment.
- An entry reaches the other window within 1 second on the same network, with 200 people connected.
- A window that stands still beside a busy team stays under 5% of a core.
- Every screen in both looks and sizes, pressed with real clicks, in two real windows at once.

## 12. Risks

| Risk | What we do |
|---|---|
| Blood on Linux or many open connections do not work well | Experiments first, with a way out for each |
| A secret nobody knows of is sent | Sharing is a choice for each project, the warning is plain, and stopping deletes the hub's copy |
| The hub is broken into | Small program, few calls, outside review before strangers, the list of allowed teams until then |
| Two computers work on one task | Turns, a branch for each turn, and the hub's word before a merge |
| The hub's disk is lost | Backup each night. Computers hold the logs of their own tasks and send again what is missing |
