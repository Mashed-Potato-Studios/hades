# Hades Step 1, Plan 4: Desktop App Implementation Plan

> **For agentic workers:** You are given one task number. Read "Rules for every worker", "How the app works" and your task. Do only your task. Steps use checkboxes for tracking.

**Goal:** A macOS window in which one person sets up models and takes tasks from Spec to Merge with agents.

**Architecture:** Three threads. The window thread draws `State` and turns clicks into `Msg`. The desk thread records what the person decides and passes on what is new in the log. The line thread drives one task at a time with the engine. They talk through three channels (`Wires`), and the event log stays the only link between the person and a working agent.

**Tech Stack:** Blood 0.0.21, its `ui`, `ui.app` and `ui.desktop` packages, `hades.engine`, `hades.core`.

This plan differs from plans 1 to 3. Task 1 is written out in the repository. Tasks 2 to 6 fix files, signatures, control names and required tests, but the worker writes the code, because the tasks are carried out by separate agents that are reviewed one by one.

## Who does what

| Task | Files | Done by |
|---|---|---|
| 1. Shared core and threads | `types`, `words`, `update`, `desk`, `line`, `keychain`, `view`, `main` | Orchestrator, finished |
| 2. Settings and keys | `config.blood`, `config_tests.blood` | Worker |
| 3. Tasks pane | `tasks_view.blood`, `tasks_view_tests.blood` | Worker |
| 4. Session pane | `session_view.blood`, `session_view_tests.blood` | Worker |
| 5. Change pane | `change_view.blood`, `change_view_tests.blood` | Worker |
| 6. Settings screen | `settings_view.blood`, `settings_view_tests.blood` | Worker |
| 7. Joining it up | an agent run through both threads, start script, documents | Orchestrator |
| 8. Independent review | reads only | Worker that wrote none of it |

Tasks 2 to 6 touch no file in common, so they run at the same time.

## Rules for every worker

1. Work only in your own worktree. Change only the two files of your task. If you think another file must change, do not change it: say so in your report.
2. `export PATH="$HOME/.blood/bin:$PATH"` first. The compiler is Blood 0.0.21. It is new, so do not guess syntax from other languages.
   - Read `~/.cache/blood-src/blood/skills/blood/references/traps.md` and `language.md` first.
   - UI: `~/.cache/blood-src/blood/pkg/ui/README.md`. Ready-made controls: `~/.cache/blood-src/blood/pkg/ui/kit/*.blood`. Use these before making your own.
   - Look at `pkg/app/view.blood`, `update.blood` and `screen_tests.blood` for the style of this project.
3. Write the tests first and see them fail, then write the code.
4. Check your work with exactly these commands, and repeat until all are clean:
   - `blood check pkg/app`
   - `blood test pkg/app -k "<part of a test name>"` while working, and `blood test pkg/app` at the end
   - `blood lint pkg/app` with no finding in your files. Findings in `config.blood` about unused rows belong to task 2.
   Run one `blood` command at a time. Never weaken, skip or delete a test to make it pass.
5. Functions stay under 50 lines and files under 400. Do not add packages, settings or abstractions nobody asked for. Every public name gets a one-line `///` comment in plain words.
6. Text on screen is plain English for a person who does not know the code. State is always shown in words, never by colour alone. Every control has a label a screen reader can say; the `ui` controls do this if you pass a real label.
7. Text that comes from a model, a repository or a command is untrusted. Only show it. Never let it decide anything.
8. Never read, print or look for API keys, Keychain items or files outside the worktree and `~/.cache/blood-src`. Do not use the network. Do not open the app window. Do not push.
9. Commit your two files with the message given in your task and nothing else in it.
10. Report: what you did, the last lines of the three commands, anything you could not do, and anything in this plan that was wrong. A failure reported plainly is a good report.

### Blood in this project: what goes wrong most often

- Array literals become a `Vec` only with a type: `let xs: Vec<str> = []`.
- Struct update moves fields. Write `Thing { a: 1, ..old.clone() }`.
- Keep a parameter with `.clone()`. `cannot move out of read parameter` means you need it.
- Closures can only be passed as arguments: `v.col("k", ui.Box {}) { mut v => ... }`.
- `if xs.any { x => ... } { ... }` does not parse. Put the answer in a `let` first.
- `"$$"` is a literal dollar sign. `"${a.b}"` inserts a value.
- A `catch` arm names a variant: `catch { BadConfig.Field(why) => ... }`. `_ => ?` passes the rest on.
- `v.text(key, text, ui.StyleId.none())` needs a key that is unique among its siblings. In a loop use `v.row_ix(i, ...)` or `v.col_ix(i, ...)`.
- A style: `let st = v.style(ui.Style { color: .Some(t.muted) })`, with `let t = ui.Theme.dark()`. It lasts one frame.
- `ui.kit` controls take `THEME`.

## How the app works

- `types.blood`: `State` is all a pane can see. `Msg` is all a pane can send. Both are complete for your task.
- `words.blood`: `station_name`, `status_words`, `needs_person`, `is_mine`, `actor_name`, `role_name`, `State.task`, `split_list`. Use them so that all panes say the same thing.
- `update.blood` already handles every `Msg`. A pane never changes state itself.
- `view.blood` calls your `draw_…(s, mut v)` inside a box with padding. In tests its controls are found by path:
  tasks pane `at(["panes", "tasks", …])`, new task form `at(["panes", "new", …])`, session `at(["panes", "session", …])`, change `at(["panes", "change", …])`, settings `at(["settings", …])`. A container's key is part of the path, and so is the index in a `row_ix`: use `.index(i)` on the `ui.Id`.
- `ui.kit.button(mut v, "key", …)` is found at `"key"`.
- Test helpers in `screen_tests.blood`: `press(s, id)` and `type_in(s, id, text)` return the messages sent, `says(s, id)` returns what a screen reader says, or `""` if nothing is there. `a_state()` and `a_task("t1")` in `update_tests.blood` make data.

## Task 1: Shared core and threads (finished)

- [x] Types, update rules, both threads, window layout, thread-safe Keychain layer, test helpers.
- [x] A person takes a task from Spec to Merge through both threads in a real repository.

Found on the way: two SQLite connections opened at the same instant refuse each other, so both threads share one. Blood's live environment and Keychain layers work only on the main thread, so the app uses a snapshot and its own binding.

## Task 2: Settings and keys

**Files:** `pkg/app/config.blood` (replace the stub), `pkg/app/config_tests.blood` (create)

**Interfaces:** keep every signature in the stub exactly. Consumes `Config`, `SettingsDraft`, `split_list`, `role_id`, `ui.desktop.CredentialHost`, `hades.engine.Settings`, `Agent`, `Limits`, `ModelRef`.

**What it must do:**

- `config_from(draft)`: turns typed settings into a `Config`, or fails with `BadConfig.Field` and a sentence that says what to fix. `turns` 1 to 1,000, `tokens` 1,000 to 100,000,000, `command_minutes` 1 to 120; all whole numbers. Toolchains: `split_list`, and each must start with `/` and hold no `"` , `\` or line break. Then everything `check_config` checks.
- `check_config(c: Config) fails { BadConfig }` (new, public), used by `config_from`, `load_config` and `save_config`:
  - Provider IDs: 1 to 64 characters from `a-z`, `0-9` and `-`, no two the same.
  - Addresses: start with `https://`; or `http://` only for `localhost`, `127.0.0.1` or `[::1]`, followed by nothing, `:` or `/`. No `@`, spaces, quotes, backslashes or control characters. No `/` at the end.
  - A role is either wholly empty (provider and model both empty) or names a provider that exists and a model that is not blank.
  - The same number limits as above, a device that is not empty, and the same toolchain rule.
- `load_config(dir)`: reads `$dir/settings.json`. If there is no such file, returns `default_config("mac-<nanoseconds>")` and saves it, so the device name stays the same from then on. A file that is not valid fails with `BadConfig.Field` and names the file. It is never replaced or repaired silently.
- `save_config(dir, c)`: checks, then writes `settings.json` so that a crash cannot leave half a file: write a temporary file in the same folder, then rename it over the old one. Look in `std.sys` for a ready-made atomic write first.
- `store_key(provider, key)`: refuses a key shorter than 8 characters, because shorter ones are not removed from logs, and any key with characters outside `!` to `~`, or `"` or `\`. The error must not contain the key. Stores under service `hades`, account = provider ID.
- `forget_key(provider)`: deletes it. A key that is not there is not an error.
- `keys_held(c)`: the IDs of the providers in `c` that have a key. `NotFound` means no; any other error is passed on.
- `engine_settings(c)`: one `hades.engine.Agent` per role that is set up, with ID `role_id(role)`, the role's instructions, and a `ModelRef` holding the provider's `api`, `base_url`, the model and the key. A role whose provider has no key is left out, except for an `http://` address on this Mac, where the key is `""`. Limits: `turns`, `tokens`, and `command_ns` = minutes in nanoseconds. Toolchains as they are.

**Tests to write** (use `ui.desktop.CredentialHost.Memory` and `std.test.TempDir`; `pkg/engine/session_tests.blood` shows how):

- [ ] A saved config loads back equal, twice, and the device name does not change between two loads of a new folder.
- [ ] A broken `settings.json` fails and is still there, byte for byte.
- [ ] Each rule above has one accepted and one refused example. Include `http://localhost:x@example.com`, `http://localhost.example.com` and `http://example.com` as refused.
- [ ] `store_key` refuses `short` and a key with a line break, and the message does not contain the key.
- [ ] `engine_settings` leaves out a role without a key, keeps a local one without a key, and converts minutes.
- [ ] The settings file does not contain a stored key.

**Commit:** `feat: save settings and keep keys in the keychain`

## Task 3: Tasks pane

**Files:** `pkg/app/tasks_view.blood` (replace), `pkg/app/tasks_view_tests.blood` (create)

**Interfaces:** `pub fn draw_tasks(s: State, mut v: ui.View<Msg>)`, `pub fn draw_new_task(s: State, mut v: ui.View<Msg>)`.
Also `pub struct TaskGroup { pub title: str, pub tasks: Vec<hades.core.Task> }` and `pub fn task_groups(tasks: Vec<hades.core.Task>) -> Vec<TaskGroup>`.

**What it must do:**

- `task_groups`: first "Waiting for you" with every task for which `needs_person` is true; then one group per station in the order of the line, for the other unfinished tasks; then "Finished". Order inside a group is the order given. Empty groups are left out. Every task is in exactly one group.
- `draw_tasks`: a row with buttons `new` ("New task") → `ShowNewTask` and `settings` ("Settings") → `ShowSettings`. Below, in a scroll with key `list`, for each group a column `.index(g)` holding its title with key `title`, then for each task a button `.index(i)` → child `open` → `OpenTask`. Its label holds the task's title, its project folder's last name, its station and `status_words`. The open task is visibly and audibly selected (`ui.SELECTED`, as `ui.kit.tabs` does). A title longer than 80 characters is cut with `…`, never in the middle of a character. With no tasks, say so and say what to do.
- `draw_new_task`: fields `repo` ("Project folder"), `title` ("What should be done"), `branch` ("Base branch"); a checkbox or switch `network` ("Commands may use servers on this Mac") → `DraftLocalNetwork`, with a sentence under it saying that this reaches every server on this Mac, including databases; a sentence saying that Hades does not run git hooks, so checks from hooks must be in the test command; buttons `create` ("Create task") → `CreateTask` and `back` ("Back") → `ShowLine`.

**Tests to write:**

- [ ] `task_groups` with tasks waiting, paused, asking for network, owned by the person, working at two stations, merged and cancelled: right groups, right order, none lost, none twice.
- [ ] Pressing a task opens that task, also in the second group.
- [ ] A screen reader hears title, station and status words.
- [ ] Every button and field of both screens sends its message. Fields send the new text.
- [ ] No tasks: the hint is shown.

**Commit:** `feat: show tasks by who has to act`

## Task 4: Session pane

**Files:** `pkg/app/session_view.blood` (replace), `pkg/app/session_view_tests.blood` (create)

**Interfaces:** `pub fn draw_session(s: State, mut v: ui.View<Msg>)`.
Also `pub struct Line { pub who: str, pub text: str }` and `pub fn session_lines(log: Vec<hades.core.Event>) -> Vec<Line>`.

**What it must do:**

- `session_lines`: what a person wants to read of the log, oldest first. Messages as they are. `ToolCalled` as "used <tool>" with its input cut to 200 characters. `ToolFinished` only if it failed, with its output cut to 400 characters. Network questions and answers with the exact command, uncut. Rejections, pauses and cancellations with the reason. Other events as one short sentence, for example "started Build" or "tests passed" / "tests failed with exit code 2". `TokensUsed` is left out. `who` is `actor_name`. Cuts end in `…` and never split a character. Only the newest 200 lines are kept; if there were more, the first line says how many are only in History.
- `draw_session` without an open task: a hint. With one: title with key `title`; a line `status` with station, `status_words`, rounds and tokens; `last_reason` with key `reason` if it is paused or rejected; and the text from `s.holds` for this task with key `hold` and a button `again` ("Try again") → `TryAgain`.
- A scroll `session` with the lines, and under them `s.live` with key `live` while it is not empty.
- If `network_asked` is not empty, a box `ask` with the exact command (key `command`), a sentence that the command can send the project's files elsewhere and that yes counts once, and buttons `allow` ("Allow once") → `AllowNetwork`, `refuse` ("Refuse") → `RefuseNetwork`.
- A row `message` with a field `text` ("Message to the agent") → `DraftMessage` and a button `send` ("Send") → `SendMessage`.
- A row `actions` that shows only what makes sense now: `stop` ("Stop") → `PauseTask` when running or asking for network; `resume` ("Resume") → `ResumeTask` when paused; `take` ("Take over") → `TakeOver` when unfinished, at Spec, Plan, Build or Review, and not `is_mine`; `give` ("Give to the agent") → `HandBack` when `is_mine`; `done` ("Done") → `FinishBuild` when `is_mine` at Build and not paused; `cancel` ("Cancel task") → `AskCancel` when unfinished. Nothing for a finished task.
- When `is_mine` at Build, a sentence with key `where` that says to edit the files in `worktrees/<task id>` in the Hades data folder and then select Done.
- When `is_mine` at Spec with no criteria yet, a form `spec`: fields `goal`, `tests` ("Test command"), one row per criterion `.index(i)` in a column `criteria` with field `text` and button `drop` ("Remove"), buttons `add` ("Add criterion") and `submit` ("Submit spec").
- When `is_mine` at Plan, a form `plan`: the numbered criteria, one row per step `.index(i)` in a column `steps` with fields `text`, `files`, `meets` and button `drop`, buttons `add` ("Add step") and `submit` ("Submit plan"). `DraftStep` sends the whole step with the one field changed.
- `ui.kit.dialog` with key `cancel_ask` when `s.ask_cancel` is not empty: says that the log is kept; buttons `yes` ("Cancel task") → `ConfirmCancel`, `no` ("Keep task") → `KeepTask`. Another with key `remove_ask` when `s.ask_remove` is not empty: says that the worktree holds changes that are not in any commit and will be lost; buttons `yes` ("Delete the changes") → `RemoveWorktree`, `no` ("Keep the files") → `KeepWorktree`.

**Tests to write:**

- [ ] `session_lines`: every kind of event above, the cuts with a multi-byte character on the edge, and 250 messages.
- [ ] For a task that is running, paused, asking for network, mine at Spec, Plan and Build, waiting at Merge, and merged: exactly the right actions are there (`says` is empty for the others).
- [ ] Every button and field sends its message.
- [ ] The network box shows the whole command, also one of 500 characters.
- [ ] Both dialogs show only when asked, and their buttons work.

**Commit:** `feat: show the live session and let a person steer it`

## Task 5: Change pane

**Files:** `pkg/app/change_view.blood` (replace), `pkg/app/change_view_tests.blood` (create)

**Interfaces:** `pub fn draw_change(s: State, mut v: ui.View<Msg>)`.
Also `pub enum DiffKind { File, Hunk, Added, Removed, Same }`, `pub fn diff_kind(line: str) -> DiffKind`, `pub fn test_report(log: Vec<hades.core.Event>) -> str` and `pub fn history_line(e: hades.core.Event) -> str`.

**What it must do:**

- `diff_kind`: from the start of a unified diff line. `+++ `, `--- `, `diff `, `index `, `new file`, `deleted file`, `rename ` and `similarity ` are `File`; `@@` is `Hunk`. A removed line whose text starts with `-- ` looks like `--- `; to tell them apart is not possible from one line, so accept that and say so in a comment.
- `test_report`: the newest `TestFinished` as "Passed" or "Failed with exit code N", the commit's first 12 characters and the output; `""` if there is none.
- `history_line`: UTC time as `YYYY-MM-DD HH:MM:SS`, `actor_name`, and what happened in a few words, always one line of at most 200 characters. Every kind of event, including tokens and tool calls.
- `draw_change`: `ui.kit.tabs` with key `tabs` and labels "Diff", "Tests", "History" → `PickTab`. Without an open task, a hint.
- Diff tab: if `s.changed_tests` is not empty, a warning callout `weakened` that lists every one of these files. Then the diff in a `v.list` with key `diff`, so that 50,000 lines stay fast; `pkg/proofs/stream_window.blood` shows `v.list` with `ui.VList`. `State` holds no `VList`, so find the shown rows from the pane's scroll offset if the library allows it. If it does not, show the first 5,000 lines in a normal scroll and say in the pane how many are left out, and report this. Added and removed lines keep their `+` and `-`.
- Tests tab: `test_report` in a scroll with key `tests`, or that no tests have run.
- History tab: a scroll `history` with `history_line` of the newest 500 events, newest first, and how many are not shown.
- Under the tabs a row `decide`, only when the person can decide: at Spec or Merge when the status is `WaitingForPerson` and no network question is open, and at Review when `is_mine` and not paused. Buttons `approve` → `Approve` and `reject` ("Reject") → `Reject`, and a field `reason` ("Why not") → `DraftReason`. The approve label says what it approves: "Approve spec", "Approve change <first 12 of head>", "Merge <first 12 of head> into <base branch>".
- At Spec, above `decide`, show goal, numbered criteria and the exact test command with keys `goal`, `criteria`, `test_command`, because approving the spec approves that command.
- At Merge, above `decide`, also show the `weakened` warning, whatever tab is open.

**Tests to write:**

- [ ] `diff_kind` for each kind. `history_line` for every kind of event, with a fixed time, a multi-line message and a long one.
- [ ] `test_report` takes the newest of two.
- [ ] `decide` is there exactly when it should be: all stations, each with waiting, running and paused.
- [ ] Buttons, tabs and field send their messages, and the approve label names the commit.
- [ ] The list of changed tests is shown at Merge while the History tab is open.
- [ ] A diff of 50,000 lines draws in a test in under 2 seconds.

**Commit:** `feat: show the change and let a person approve or reject it`

## Task 6: Settings screen

**Files:** `pkg/app/settings_view.blood` (replace), `pkg/app/settings_view_tests.blood` (create)

**Interfaces:** `pub fn draw_settings(s: State, mut v: ui.View<Msg>)`.

**What it must do** (everything inside one scroll with key `form`, then a row `end` under it):

- Section `providers`: one column per provider `.index(i)` with fields `id` ("Name") and `url` ("Address") → `DraftProvider` with the whole provider; the kind in words ("Claude" or "OpenAI-compatible"); the text `key` that says "Key saved in your Keychain" if its ID is in `s.keys`, else "No key yet"; buttons `paste` ("Paste key from clipboard") → `PasteKey`, `forget` ("Forget key") → `ForgetKey` only if there is a key, `drop` ("Remove provider") → `DropProvider`. Buttons `add_claude` ("Add Claude") and `add_openai` ("Add OpenAI-compatible") → `AddProvider`. One sentence: copy the key, then select Paste; Hades never shows it. One sentence: save a new name before pasting its key.
- `paste` and `forget` send the provider ID that is saved in the draft.
- Section `roles`: one column for each `Role` in order `.index(i)`: `role_name`, a choice of provider `provider` (buttons `.index(p)` in a row, the chosen one marked `ui.SELECTED`, or `ui.kit.select` if it needs no extra state) → `DraftRole` with the whole role, fields `model` ("Model") and `notes` ("Extra instructions") → `DraftRole`, button `check` ("Check model") → `CheckRole`. If builder and reviewer have the same provider and model, not blank, one sentence `same` recommends a different model for review.
- Section `limits`: fields `turns` ("Turns per session"), `tokens` ("Tokens per task"), `minutes` ("Minutes per command"), `toolchains` ("Toolchain folders, with commas") and a sentence that agents can read these folders.
- Row `end`: `save` ("Save") → `SaveSettings`, `back` ("Back") → `ShowLine`.

**Tests to write:**

- [ ] Every control sends the right message, for the second provider and the second role too.
- [ ] Changing one field of a provider or role keeps the others.
- [ ] The key text and the `forget` button follow `s.keys`.
- [ ] The advice about the same model shows only when it applies.
- [ ] No control shows a key: `State` holds none, so check that `says` for `key` is one of the two sentences.

**Commit:** `feat: add the settings screen`

## Task 7: Joining it up

- [ ] Merge the five branches. All tests, lint and check on the result.
- [ ] A scripted model takes a task from Spec to Merge through both threads, with one failed test and one rejected review; Stop during a request; closing while an agent works.
- [ ] Read every worker's code against its task.
- [ ] `scripts/run-app.sh` builds and opens the app.
- [ ] Record results and known limits in the spec.

## Task 8: Independent review

A worker that wrote none of this reads the branch against the spec, sections 3 to 11, and reports defects with file, line and a way to make each one happen. It changes nothing. The orchestrator checks each finding before fixing it.
