# Hades step 1: agent engine and factory line

- **Date:** 2026-12-23
- **Status:** approved, and built; section 13 says what was measured
- **Name:** "Hades" is a working name taken from the repository

## 1. Purpose

Hades is a coding agent built as a software factory. People and agents share one
line that turns a task into a reviewed, tested merge. Every change records who
asked for it, which agent wrote it, what tests ran and who approved it.

The whole product is built in three steps, each with its own spec:

1. **Agent engine and one full line, on macOS, for one person** (this spec)
2. Shared rooms with live collaboration
3. Mobile apps: iOS, then Android

### Done when

A person opens a real Git repository in Hades, enters a small task, and the task
reaches a reviewed, tested merge on the base branch, with every step in the event
log. This works with a Claude model and with a model behind an OpenAI-compatible
endpoint.

### Out of scope for step 1

Accounts, permissions between people, live sync, mobile, a full code editor,
Windows, Linux, pushing to remotes, pull requests, and running two agent sessions
at the same time.

## 2. Constraints

- The app is written in Blood, pinned to toolchain `0.0.21`. Blood is pre-alpha
  with no backward compatibility before 1.0, so upgrades are deliberate changes.
- macOS 15 or newer on Apple Silicon.
- Blood's TLS and cryptography are unaudited, so they never handle API keys or
  provider traffic.
- Provider use needs API keys, billed per use by the provider.

## 3. The line

| Station | Worker (default) | Output | Gate to move on |
|---|---|---|---|
| Spec | Planner agent | Goal, acceptance criteria, test command | A person approves |
| Plan | Planner agent | Ordered steps, each naming the criteria it meets and files likely to change | Every acceptance criterion is named by at least one step |
| Build | Builder agent | A commit in the task's worktree | There is a new commit |
| Test | Engine | Test command, exit code, output | Exit code is 0 |
| Review | Reviewer agent | Approve, or reject with reasons | An allowed actor approves |
| Merge | Engine | Updated base branch | A person approves, then the merge succeeds |

Rules:

- **Ownership:** a person or an agent can work any station except Test and Merge,
  which the engine always runs. The owner can change while a task is in progress.
- **Taking over:** a person who takes over Build edits the worktree in their own
  editor, then selects **Done**. The engine commits the result under their name.
- **No self-approval by agents:** an agent identity that wrote any part of a task's
  change cannot approve that change. A person can approve their own work, because
  step 1 has only one person.
- **Approvals name a commit:** review and merge approvals are tied to an exact
  commit. Any new commit voids them.
- **Rework:** a failed test or rejected review returns the task to Build with the
  reasons. After 3 failed rounds the task pauses and asks the person.
- **Changed tests are visible:** the Review and Merge screens list any test file
  the change edits or deletes, so a gate cannot be passed quietly by weakening it.
- **Queue:** any number of tasks can exist. One agent session runs at a time and
  the rest wait in order.

Task states are `Queued`, `Running`, `WaitingForPerson`, `Paused`, `Merged` and
`Cancelled`. Cancelling keeps the log. It removes the worktree only after the
person confirms, if the worktree holds changes.

## 4. Architecture

One Blood workspace with three packages. Dependencies point one way:
`app -> engine -> core`.

| Package | Responsibility | Access to the system |
|---|---|---|
| `core` | Event types, line rules, and the function that turns events into task state | None (`caps: []`) |
| `engine` | Agent loop, providers, tools, sandbox, Git, event store, Keychain access | Files, processes, clock |
| `app` | Desktop window: draws state and turns clicks into commands | UI host |

`core` is pure, so line rules are tested without files, network or time. `engine`
never imports UI code, so step 2 can host it in a server. System access goes
through Blood services, which tests replace with in-memory versions.

### Data flow

1. The person acts in the app, which sends a command to the engine.
2. The engine checks the command against current state using `core`.
3. The engine appends events to the store.
4. `core` folds the new events into a new state value. Existing values are not mutated.
5. The app redraws from the new state.

The UI thread never waits on a provider, process or Git command. Partial model text
is shown live; the finished message is what gets stored.

## 5. Event log

Events live in one SQLite file, through Blood's `sql` and `sql.sqlite` packages, at
`~/Library/Application Support/Hades/hades.db`. The folder is readable only by the
person's macOS account.

| Field | Meaning |
|---|---|
| `event_id` | Unique across devices: device ID plus a per-device sequence number |
| `task_id` | The task it belongs to |
| `actor_kind`, `actor_id` | Person, agent or engine, and which one |
| `at` | UTC time |
| `kind`, `version` | Event type and payload version |
| `payload` | JSON |

Event kinds cover task creation, ownership changes, station starts and results,
messages, tool calls and results, commits, test runs, approvals, rejections, token
use, pauses, cancellations and merges.

- The application only inserts events. It has no update or delete path.
- An event is stored before its effect is shown as complete.
- An unknown event kind or version stops loading with a clear error. It is never skipped.
- API keys are never put in events. Tool output is also checked for the exact value
  of every stored key, and matches are replaced before storage.
- Tool output over 256 KiB is stored as its beginning and end, with the omitted
  byte count recorded.

## 6. Agent engine

An agent is an identity with a role, a model and instructions. A session repeats:
send the conversation, stream the reply, run any requested tools, append the
results. It ends when the agent submits its station's output or reaches a limit.

### Tools

| Tool | Behaviour |
|---|---|
| `read_file` | Reads a file in the worktree |
| `search` | Searches file names or contents in the worktree |
| `edit_file` | Replaces exact text, or creates a file; fails if the text is missing or not unique |
| `run_command` | Runs a command in the sandbox |
| `submit` | Submits the station's output |

File paths are resolved, including symlinks, and refused if they fall outside the
worktree or touch its `.git` entry. Planner and reviewer agents do not receive
`edit_file`, and their commands run with the worktree read-only.

### Limits

These defaults are settings: 60 turns per session, 1,000,000 tokens per task and 10
minutes per command. Reaching one pauses the task and tells the person which limit
it was. A command that times out is killed with every process it started.

Tokens a provider reread from its cache are not counted. Resuming a task gives it a
fresh allowance of rounds and tokens.

### Steering

A message sent during a session is delivered before the next model request.
**Stop** cancels the current request or command and pauses the task.

## 7. Providers

Two adapters share one small interface: conversation and tools in; text, tool
calls, token use and a stop reason out.

- **Claude:** Anthropic Messages API, with streaming and tool use.
- **OpenAI-compatible:** Chat Completions API, with streaming and tool calls, at a
  base URL the person sets. This covers OpenAI, OpenRouter and local servers such as
  Ollama. A model must support tool calls; Hades checks this when it is added.

Each agent role chooses its own provider and model. The app recommends, but does not
require, a different model for review than for building.

### Transport

Requests run through `/usr/bin/curl`, reading its streamed output.

- `-q` is the first argument, so a personal curl configuration is ignored.
- The key is passed in configuration on standard input, never in arguments or
  environment variables, where other processes could see it.
- The request body goes in a private temporary file (mode `0600`) that is deleted
  after the request.
- Certificate checks are always on, and redirects are not followed.
- Plain `http` is allowed only for loopback addresses.

Rate limits, overload and connection failures are retried up to 4 times with
increasing delays, honouring `Retry-After`. A reply that breaks off is discarded, and
none of its tool calls run. Authentication and invalid-request errors are not retried.

If a provider asks for a wait of more than 5 minutes, the task pauses instead.
Each Claude turn is sent back exactly as it was received, because current models check
that the earlier conversation was not changed.

### Keys

Keys are stored in macOS Keychain through Blood's `ui.desktop` credential service.
The engine receives that service from the app, so it does not depend on UI code.

## 8. Safety

Model output, repository contents and command output are all untrusted. Text in them
can never approve a gate, change a setting or grant access. Only the app's own
controls can.

### Sandbox

Every agent command and every test run uses `/usr/bin/sandbox-exec`, with a profile
that starts from deny and allows only:

- writes to the task's worktree and its private temporary folder, excluding the
  worktree's `.git` entry
- reads of the worktree, system libraries and tools, and toolchain folders the person
  adds in settings
- starting child processes, which inherit the same limits

The home folder is unreadable apart from allowed paths. Keychain services, Apple
events, launching other apps, and signalling processes outside the sandbox are all
blocked. The environment is rebuilt from a short allowlist, and `HOME` points to the
task's private folder.

If the sandbox cannot start, the command does not run. There is no unsandboxed fallback.

Apple marks `sandbox-exec` as deprecated. It works on the target system today. It is
isolated in one module so it can be replaced.

### Network

Commands have no network. When one needs it, such as a dependency install, the agent
asks and the person sees the exact command. Approval covers that one run, and the
file limits still apply. An approved command can send the worktree's contents
elsewhere, and the prompt says so.

A task can also be allowed to use `127.0.0.1`, for test suites that start a server.
It is off by default and only a person can turn it on, because it reaches every server
on the Mac, including databases.

### Git

Only the engine changes Git state. For its commands, the engine:

- gives the Git directory and worktree explicitly instead of trusting files in the worktree
- disables hooks, because hook scripts stored in a repository can be edited by an agent
- records the agent and task in the commit message

Because hooks are disabled, checks a project normally runs in hooks must be part of
its test command. The app says this when a project is added.

The person approves the test command with the spec. It is stored in the event log, not
in the repository, so an agent cannot change it by editing a file.

## 9. Worktrees and merging

Each task gets a branch, `hades/<task-id>`, and a worktree under
`~/Library/Application Support/Hades/worktrees/`. The base branch and its commit are
recorded when the task starts.

To merge:

1. If the base branch has moved, the engine merges it into the task branch. This makes
   a new commit, so Test and Review run again. Conflicts return the task to Build.
2. The person approves the exact commit.
3. If the base branch is checked out, that checkout must have no uncommitted changes.
   Otherwise the merge waits and the app explains why.
4. The base branch is fast-forwarded, only if it is still at the expected commit.

Hades never force-updates a branch, discards the person's changes or pushes.

## 10. Desktop app

`2026-12-24-hades-panels-design.md` replaces this section. Launch and setup already follow it. The three
panes below stay until its workspaces and panels are built.

One window with three panes:

- **Left:** projects, and tasks grouped by station. Tasks waiting for the person are first.
- **Centre:** the selected task's live session, with a message box, **Stop** and
  **Take over**.
- **Right:** tabs for the change, test output and history, with **Approve** and
  **Send back**. Sending back requires a reason. Approving is possible only while the
  newest change is on screen.

Above the centre and right panes, a track shows the six stations, who holds each one and
where the task is. How the window looks and moves is in
section 8 of that design.

Settings cover providers, keys, models per role, limits and toolchain folders. Every
control works from the keyboard and has a screen reader label. Status is shown in
words as well as colour.

## 11. Errors and recovery

- Every failure is typed. The person sees what failed and what they can do; the log
  keeps the detail. Errors are not silently ignored.
- If the store cannot be written, all work stops, because unrecorded work breaks the
  main promise of the product.
- After a crash, a task that was running opens as `Paused` and marked interrupted.
  Commands are never repeated automatically. The person chooses to resume or cancel.
- If a crash falls between a Git change and its event, startup compares the task branch
  and base branch with the log and records what it finds before work continues.

## 12. Testing

Tests are written first. The target is at least 80% coverage. If Blood 0.0.21 cannot
report coverage, that is stated and the behaviours below are the bar.

| Level | What it proves |
|---|---|
| `core` unit and property tests | Gates, rework limit, void approvals, no self-approval by agents; any valid event sequence rebuilds the same state |
| Engine tests with test doubles | Agent loop, limits, both provider formats, broken streams, retries, key redaction |
| Integration tests on scratch repositories | Worktrees, commits, moved base branch, conflicts, uncommitted changes, crash recovery |
| Sandbox tests on the real system | Blocked: outside writes, home reads, `.git` edits, symlink escapes, network, Keychain, launching apps |
| Full line with a scripted model | A task goes from Spec to Merge, including one failed test and one rejected review, at no API cost |
| Headless UI tests | Main controls send the right command; tasks waiting for the person are shown |
| Live checks, run by hand | One small task per provider, using the person's own key |

Independent test groups run in parallel.

## 13. Risks

The first four are proved with small experiments before the features that rely on them.

| Risk | How it is handled |
|---|---|
| Streaming a child process while the UI stays responsive is unproven in Blood | First experiment; `curl` output shown live in a window |
| A deny-by-default sandbox may block real compilers and test tools | Test against real projects early; widen only specific paths |
| Blood's SQLite is a new implementation | Crash tests; also check the file with the system `sqlite3` |
| Blood UI may lack something for diffs or long sessions | Build both views early with large sample data |
| Blood changes or has compiler bugs | Pinned toolchain; keep code simple; upgrade on purpose |

### Checked so far, on the development Mac

- Blood 0.0.21 builds and tests a sample project, and its sample UI app builds and
  stays running.
- `curl` reaches the Anthropic and OpenAI APIs with verified certificates.
- A trial sandbox profile blocked network, outside writes, home reads and `.git`
  edits. It started from allow, not deny, so the stricter profile above is still unproven.
- Git commits made by the engine's method work on a worktree whose `.git` entry is
  protected from the sandbox.

### Proof results

Measured on the development Mac on 2026-12-23 with Blood 0.0.21, while carrying out plan 1.

| Risk | What ran | Result |
|---|---|---|
| Streaming while the UI stays responsive | A child process streamed 289,953 bytes into a window for 8 seconds | Passed: longest gap between UI ticks 38 ms, limit 100 ms |
| Strict sandbox and real tools | C, Swift, Python, Make and Git, then 18 escape attempts, with the deny-by-default profile | Passed: the tools worked and every escape was blocked |
| Blood's SQLite | 20 forced kills during writes, checked with the system `sqlite3` | Passed: 1,928 events, none lost, integrity check clean |
| Large diffs and long sessions | A 50,000-line list scrolled beside the live stream | Passed for the list. A session view with long history is untested |

What these results do not cover:

- The window proof times the UI thread. Nobody has yet confirmed by eye that the window draws correctly.
- The crash proof covers the app being killed, not a power cut.

Known sandbox limits:

- A test suite can open a server on `127.0.0.1` only if the person allows it for the task.
- A sandboxed command cannot read the repository's git folder, or create a `.git` folder
  anywhere. A planted repository could otherwise make the engine's git run its programs
  outside the sandbox. Test suites that create ordinary git repositories therefore fail;
  bare ones work.
- When a command ends, its whole process group is stopped. A program that deliberately
  starts its own session survives, still inside the sandbox. If the person had allowed
  that command to use the network, it keeps that access until it exits.
- A cancel that arrives in the instant the base branch is being moved comes too late.
- A command can read the names of the person's running background jobs through `launchctl`. It cannot create one, and stopping one is untested.
- Tools that start their own `sandbox-exec`, such as `swift build`, need their own sandbox turned off.

### Desktop app results

Measured on 2026-12-24, after the redesign and the fixes from two independent reviews. All 190
tests pass without cached results. Lint gives three style suggestions and no warnings.

- A scripted model takes a task from Spec to Merge through both threads, with one failed test
  and one rejected review. Stop ends a request in progress, a network question waits for the
  person, and closing the window pauses the working agent.
- Every pane is measured with long content in windows of 1360x860 and 1080x700: the buttons a
  person needs to decide stay on screen, and long text scrolls.
- Every scene in `scripts/shots.sh` was drawn to a picture and looked at. Pictures taken at
  different moments differ, so the track and the task list do move.
- `scripts/run-app.sh` builds and opens the app.

The reviews found 18 real faults. The two worst let an API key reach the event log or the window
when a command or a provider repeated it. Every stored key is now removed first.

What these results do not cover:

- No real model has run a task. `scripts/live-check.sh` does that and uses API credit.
- The finished window was checked in pictures drawn without a screen, not in the real window.
- The still version of the window, for people who turn on Reduce Motion, has not been seen with
  that setting on.
- Stopping, cancelling or taking over in the instant between two steps of the line has no test.
- Test coverage is not measured.

Known app limits:

- The diff tab draws the first 5,000 lines and says how many are left out. History shows the
  newest 500 events and the session pane the newest 200 lines.
- Changing a provider's address or name deletes its key, so that no server gets a key meant for
  another. The person pastes it again.
- Keys are pasted from the clipboard, because the window library has no password field. The key
  stays on the clipboard until something else is copied.
- The line works on one task at a time.
- Preparing a very large change for display can delay Stop, because both use the same thread.
- History shows times in UTC.
