# The workbench Implementation Plan

> **For agentic workers:** you get one task from this plan. Read "Global Constraints", "The contract" and your own task. The design is `docs/superpowers/specs/2026-12-24-hades-workbench-design.md`. It is binding. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Project tabs on top, tasks on the left, the session in the middle, and one dock of tools on the right: Spec, Change, Files, Terminal, Browser, Tests and History.

**Architecture:** `hades.panels` works out rectangles for the sidebar, the middle and the dock as plain data. `hades.app` draws them and gives each tool files, state and messages of its own. The engine reads uncommitted work on a thread of its own.

**Tech Stack:** Blood 0.0.21 with its own `ui`, `ui.terminal`, `pty`, `vt`, `syntax` and `std.json`. Objective-C only for the web view. Nothing from outside Blood.

## Global Constraints

- Work only in the folder you are given, and change only the files your task names, their `_tests` files, and new files your task names. If you need a change elsewhere, do not make it. Write the exact lines into your report.
- Run `export PATH="$HOME/.blood/bin:$PATH"` first. `blood check PACKAGE`, `blood test PACKAGE`, `blood test 'FULL TEST NAME'`, `blood lint PACKAGE`, `blood show NAME`, `blood map NAMESPACE`. Guides: `~/.cache/blood-src/blood/docs/guide`. Blood's packages: `~/.cache/blood-src/blood/pkg`. Never search all of `~/.cache/blood-src`; name the package's folder.
- While you work, run single tests by name. Run the whole package only before a commit. Never run two `blood build` at once.
- Tests first: write them, see them fail, then write the code. Functions under 50 lines, files under 400. Comments say why, in plain English, like the ones there.
- A function never changes a value its caller still holds: it takes a layout or a list and returns a new one.
- Do not weaken or delete a test, except those of behaviour your task removes by name. List every removed test in your report.
- No abstraction the task does not ask for. Use what is in the code already.
- Colours only from `pkg/app/look.blood`. Every button is an `action(...)` or has a name for screen readers. Sentence case, no dots or dashes between facts, no arrows on buttons. With `State.still` nothing moves by itself.
- Every control stays on screen at 1080 x 700 and 1360 x 860.
- Never open, read or change `~/Library/Application Support/Hades`, and never stop a running Hades. It is the person's. Tests use temporary folders.
- Never read keys, never use the network, never `git push`, `merge`, `stash`, `reset --hard`, and never touch another worktree. Delete what you put into `/tmp`.
- Finish with check, test and lint of your packages, the last test run with `BLOOD_NO_VERDICT_CACHE=1`. Commit on your branch with the message in your task and no attribution line.
- Report in `/tmp/hades-workbench/TASK.report.md`: what you built, the last line of each check, test and lint, the commit, every decision the plan did not settle, lines you need in files you do not own, and what you are unsure about. Say plainly what does not work.

Lessons about Blood: a closure cannot be kept in a `let`; `for x in list` borrows, so `.clone()` what you keep; `if (xs.any { … }) {` needs the parentheses; name every variant of an error enum you catch; plain `priv fn` are visible in the other files of a namespace; an update of a struct is `T { field: new, ..old }`; a literal `$` in a string is `$$`; lists do not add with `+`.

## The contract

Already in the code, so that packages do not wait for each other:

```blood
// Command: which task's uncommitted work is on screen. Empty: none.
WatchWork { task: str }
// News: the files as they are now. `files` counts the changed ones.
Work { task: str, text: str, files: u64 }
// Msg
ToggleStep { place: u64 }
OpenFile { path: str }
OpenAddress { url: str }
// State
work: str, work_files: u64, steps_open: Vec<u64>
```

Task 1 adds, in `hades.panels`:

```blood
@derive(Copy, Eq, Show, std.Json)
pub enum Tool { Spec, Change, Files, Terminal, Browser, Tests, History }

/// One row of tabs with the tool that is open. `share` is its part of the dock's height.
@derive(Eq, Show, std.Json)
pub struct Group { pub tools: Vec<Tool>, pub open: Tool, pub share: f32 = 1.0 }

/// `side` is in points. `dock` is the dock's part of what the sidebar leaves.
@derive(Eq, Show, std.Json)
pub struct Layout {
    pub side: f32 = 268.0
    pub side_folded: bool = false
    pub dock: f32 = 0.46
    pub dock_open: bool = true
    pub groups: Vec<Group> = [Group { tools: [.Spec, .Change, .Files, .Terminal, .Browser, .Tests, .History], open: .Spec }]
    /// The tool that fills the window.
    pub filled: Option<Tool> = .None
}

@derive(Copy, Eq, Show)
pub struct Rect { pub x: f32 = 0.0, pub y: f32 = 0.0, pub w: f32 = 0.0, pub h: f32 = 0.0 }

/// `docks` has one rectangle for each group, and none while the dock is closed.
@derive(Eq, Show)
pub struct Arranged { pub side: Rect, pub middle: Rect, pub docks: Vec<Rect>, pub side_shown: bool, pub dock_shown: bool }

pub fn standard() -> Layout
pub fn repaired(l: Layout) -> Layout
pub fn arrange(l: Layout, w: f32, h: f32) -> Arranged
pub fn Layout.shows(l: Layout, t: Tool) -> bool
pub fn open(l: Layout, t: Tool) -> Layout
pub fn toggle_dock(l: Layout) -> Layout
pub fn toggle_side(l: Layout) -> Layout
pub fn fill(l: Layout, t: Tool) -> Layout
/// Puts `t` into group `group` before place `at`. `group` one past the last makes a second group below.
pub fn put(l: Layout, t: Tool, group: u64, at: u64) -> Layout
pub fn resize_side(l: Layout, w: f32, to: f32) -> Layout
pub fn resize_dock(l: Layout, w: f32, to: f32) -> Layout
pub fn resize_groups(l: Layout, h: f32, to: f32) -> Layout
```

and in `hades.app` one drawing function for each tool, called with the size of its body:

```blood
pub fn draw_spec_tool(s: State, mut v: ui.View<Msg>)
pub fn draw_change_tool(s: State, w: f32, h: f32, mut v: ui.View<Msg>)
pub fn draw_files_tool(s: State, w: f32, h: f32, mut v: ui.View<Msg>)
pub fn draw_terminal_tool(s: State, w: f32, h: f32, mut v: ui.View<Msg>)
pub fn draw_browser_tool(s: State, w: f32, h: f32, mut v: ui.View<Msg>)
```

---

### Task 1: The window

**Files:** all of `pkg/panels`; in `pkg/app`: `view`, `panels`, `panels_view`, `panels_menu`, `panels_over`, `tabs_view`, `head_view`, `tasks_view`, `account_view`, `titlebar`, `decide_view` (only `draw_tabs` and its helpers), `change_view` (only what is said below), `workspaces`, `types`, `update`, `gallery`. New: `dock_view.blood`, `files_view.blood`, `terminal_view.blood`, `browser_pane_view.blood`, and `_tests` files.

**Consumes:** the contract. **Produces:** the contract's part for Task 1.

- [ ] **Layout rules.** Write the types and functions above. Rules:
  - `arrange`: with `filled`, `docks` holds one rectangle as large as the window, `middle` is empty and nothing else shows. Otherwise the sidebar gets `side`, at least 220. The dock gets `dock` of what is left, at least 360. The middle gets the rest, at least 420. If the least sizes do not fit, the sidebar shrinks to 220, then hides, then the dock hides. Hiding for lack of room is not saved. A width or height that is not finite or below 0 counts as 0. The rectangles touch, never overlap, and fill the window.
  - `repaired`: each tool exists exactly once; missing tools go to the end of the last group in the order of the enum; empty groups go; at most two groups, the tools of others join the second; `open` must be in its group, else its first tool; `dock` outside 0.2 to 0.8 or not finite becomes 0.46; `side` not finite, below 220 or above 480 becomes 268; a `share` that is not finite or not above 0 becomes 1. Doing it twice changes nothing more.
  - `open` opens the dock and the tool in the group that holds it, and leaves another tool's `filled`.
  - Taking the last tool out of a group removes the group.
- [ ] **Tests for them:** by hand at 1080 x 660, 1360 x 820, 2560 x 1360, 700 x 400 and 0 x 0; 300 fixed seeds of 40 random actions in which the tools stay complete and unique, nothing overlaps or leaves the window, and `repaired` changes nothing.

```blood
test "at 1080 points everything open has its least size" {
    let a = arrange(Layout { side: 220.0 }, 1080.0, 660.0)
    assert a.side.w == 220.0 && a.middle.w >= 420.0 && a.docks[0].w >= 360.0
    assert a.middle.x == 220.0 && a.docks[0].x == a.middle.x + a.middle.w
    assert a.docks[0].x + a.docks[0].w == 1080.0 && a.docks[0].h == 660.0
}
```

- [ ] **Old layouts.** `workspaces.json` of today holds `"layout":{"columns":[{"panels":[{"kind":"Tasks","share":1.0}],"share":1.0,"fixed":270.25,"folded":false},…],"rows":false,"used":["Tasks","Reviewer","Change"],"full":null}`. Such a file must load, keep every project, its branch, task and `hidden`, and take the width of the Tasks column as `side`. It must never be moved aside as broken. Test it with this text, also with `"full":"Change"`.
- [ ] **Top bar,** 40 points, part of the layout and not laid over it: 84 points free for the window's buttons, the project tabs (always, also with one), `+` with the name "Open a project" (`.ChooseFolder`), room that still moves the window and takes the double click, a button "Show tools" or "Hide tools", and the account. The close button of the only project is not drawn. Tabs that do not fit scroll as they do now. Tabs at the side go, with their setting; an old file with `side_tabs` still loads.
- [ ] **Sidebar, middle, dock** stand under the bar with the sizes of `arrange`. The task's head is as wide as the middle; its station names must not touch at 420 points. New task, Settings and the welcome screen fill middle and dock together.
- [ ] **Dock** (`dock_view.blood`): one row of tabs for each group, 36 points high, icon and word; where they do not fit, icons only, and the open one keeps its word. Icons have a tooltip and a name for screen readers. Tabs are dragged with `on_drag`, the landing place is lit, and the lower half of the dock makes the second group. A menu on the tab (right click and Shift-F10, or a small button on the open tab) offers the same without a pointer: Move left, Move right, Move to the other half, Fill the window. The borders between sidebar, middle, dock and groups can be dragged, and moved by 40 points with the keyboard.
- [ ] **Shortcuts:** Option-Command-1 to 7, Option-Command-B for the dock, Escape out of a filled window. Check them against `~/.cache/blood-src/blood/pkg/ui` and today's `panels_over.blood`.
- [ ] **State.** `Tab`, `State.tab` and `PickTab` go; the layout says what is open. `PanelMsg` keeps what is about projects and gets `OpenTool`, `ToggleDock`, `ToggleSide`, `FillTool`, `PutTool`, `ResizeSide`, `ResizeDock`, `ResizeGroups`. `State.tool_picked: bool` turns true when the person opens a tool and false in `clear_task`. While it is false, the dock shows Spec at Spec and Plan, and Change once `work_files > 0` or there is a `diff`. A press on a tab always opens that tool, also when it is empty.
- [ ] **Signs:** Change shows the number of changed files (`work_files` at Build, else the files of `diff`), Tests a red dot after a failed newest run, both in the name for screen readers too.
- [ ] **Tools.** Spec, Change, Tests and History are drawn by today's functions, each once. `draw_change` loses its tabs and its way to Spec. The decision row of `can_decide` stands under Spec at the Spec station and under Change at Review and Merge. If the person must decide and that tool is not open, the head shows a button "Look and decide" that opens it. Files, Terminal and Browser get their files with one sentence each: "Open a task to see its files.", "The terminal is not ready yet.", "The browser is not ready yet." Each gets its own small `…Msg` and state struct in its own file, joined by one line in `types` and `update`.
- [ ] `OpenFile` and `OpenAddress` open Files and Browser and hand the value to their state.
- [ ] **What goes:** the panels menu, handles, rows, panels for single agents, folding single panels, and their tests.
- [ ] **Gallery scenes** `dock-spec`, `dock-change`, `dock-two`, `dock-closed`, `dock-filled`, `dock-narrow`, `projects-one`, `projects-two`, `side-folded`, at both sizes. Draw them with `scripts/shots.sh` and look at each picture if you can see pictures. If you cannot, test the rectangles.
- [ ] `blood check`, `test`, `lint` for `pkg/panels` and `pkg/app`, and `blood build hades.app.main.main`. Commit `feat: put every tool in one dock on the right`.

### Task 2: Uncommitted work, live

**Files:** `pkg/engine/commit.blood` (only add), new `pkg/engine/live_change.blood`, new `pkg/app/work.blood`; `pkg/app/desk.blood`, `pkg/app/main.blood`, `pkg/app/threads_tests.blood`.

**Consumes:** `Command.WatchWork`, `News.Work`. **Produces:**

```blood
pub struct WorkNow { pub text: str, pub files: u64 }
/// Everything the worktree holds now, new files too, against where the task left its base branch.
pub fn work_now(w: Workspace, base_branch: str) -> WorkNow needs { std.sys.Process, std.sys.Clock, std.sys.Env, std.sys.Fs } fails { std.sys.IoError, GitError }
```

- [ ] `git_raw` has no place for a variable today. Give `GitPlace` a field `index: str = ""`; when set, the child gets `GIT_INDEX_FILE`. Every use that is there stays as it is.
- [ ] `work_now`: a private copy of the worktree's index in the task's `private_dir` under a name used once, `add --all` into that copy, `diff --cached` against the merge base with the same safe arguments as `diff_text`, then remove the copy, also after a failure. New objects land in the repository's store, and that is accepted. The worktree's own index, `HEAD` and files stay byte for byte the same.
- [ ] Tests with a real repository in a temporary folder: an edited, a new, a deleted and an ignored file; the index's bytes and `git status --porcelain` are the same before and after; it works while a merge is unfinished; a `.gitattributes` that calls files binary hides nothing.
- [ ] A thread of its own in `work.blood` for both diffs, uncommitted and committed. `Desk.show_change` hands its work to it, so the desk never waits for a diff. `Wires` gets the channel for it. It ends when the window closes.
- [ ] When: the open task is at Build and a tool step ended, or it is watched. Never more than one run in 2 seconds, never two at once, and nothing is sent if text and count are the same. When a task is opened at Build, once at once. A result for a task that is not open any more is dropped.
- [ ] A patch over 8 MB is not sent; the text says how large it is and how many files changed.
- [ ] A git failure while the agent is writing is not shown at once: try again at the next turn, and show it as a `Problem` after three in a row.
- [ ] `Diff` keeps its meaning: only committed work, with its commit. Test that approval still needs `diff_head == head`.
- [ ] Test that `Pause` is recorded while a slow diff runs.
- [ ] `blood check`, `test`, `lint` for `pkg/engine` and `pkg/app`. Commit `feat: read uncommitted work without stopping the desk`.

### Task 3: The session

**Files:** `pkg/app/session_view.blood`, `pkg/app/follow.blood`, `pkg/app/session_view_tests.blood`, new `pkg/app/session_lines.blood` (the pure part of `session_view`, moved) and `pkg/app/step_view.blood`.

**Consumes:** `Msg.ToggleStep`, `Msg.OpenFile`, `State.steps_open`.

- [ ] `Line` gets the whole input and output of its step. A finished step joins the line of its call instead of making a second one.
- [ ] **A failed step** is one quiet line in amber: what was tried, then "failed, the agent went on". It is never a card while the agent goes on. The red card with **Ask to fix** shows only when the task is paused or waits and the failed step is the last thing the agent did. The card says each fact once: the title names the step and does not repeat its output. Use the amber that `look.blood` has for a large change.
- [ ] **A step opens** with a press or Enter and shows its whole input and the output that was kept, in a scroll at most 260 points high. A button's name says "Show what it ran" or "Hide what it ran".
- [ ] The path in "Read …" and "Edited …" is a button that sends `OpenFile` with a path relative to the task's folder.
- [ ] **Less drawing.** The person's Hades uses about 45% of a core while an agent works. A sample shows drawing, and much of it in `measure_text`. Find out what draws a frame ten times a second and why its text is measured again; read `ui.View.memo`, `col_rev` and `docs/guide/perf.md`. Lines that did not change must not be measured again when live words arrive or a tick passes. The limit of 200 lines stays.
- [ ] A test that fails without the fix: 200 lines, warmed twice, then a frame with a longer `live` text measures only the live line. Write the numbers before and after into the report.
- [ ] Tests: a failure the agent got past, a failure that stopped the task, two calls whose results come in the other order, a step without a result yet, an output with 5,000 lines.
- [ ] `blood check`, `test`, `lint` for `pkg/app`. Commit `feat: quiet failures and open steps in the session`.

### Task 4: The sandbox's shell, and an honest Spec

**Files:** `pkg/engine/sandbox.blood`, `pkg/engine/sandbox_tests.blood`, `pkg/engine/prompts.blood`, `pkg/engine/tools.blood` (only descriptions), `pkg/app/spec_view.blood`, new `pkg/app/spec_view_tests.blood`.

- [ ] **Multi-line input.** In the sandbox `cat <<EOF` fails with "cannot create temp file for here document: Operation not permitted", in `/bin/sh` and `/bin/bash`. `/bin/zsh` works when `TMPPREFIX` is in the private folder. First a test that fails:

```blood
test "a command can pass several lines with a here document" {
    // The same helper the other tests here use.
    assert run_in(p, "cat <<EOF\none\ntwo\nEOF")?.ok
}
```

  Then choose: zsh started so that it behaves as `sh` (`ARGV0`, `emulate sh`, or a link named `sh`), or a narrower rule for the file `sh` makes. Find its name with the system's own log or `fs_usage`-free means; do not guess, and do not open `/tmp`. Commands of today must give the same results: write tests for unquoted variables that hold spaces, a pattern that matches nothing, `$$0` and `$$1`, `echo` with a backslash, exit codes, a pipe, `cd` and `&&`.
- [ ] No other rule of the sandbox gets wider. Every test in `sandbox_tests.blood` stays and passes.
- [ ] The prompt and the description of `run_command` say: temporary files belong in `$$TMPDIR`, `/tmp` cannot be written, and Git cannot be used here.
- [ ] **Spec.** A criterion is `.Done` only when the review approved this commit, or the task is merged. Look for the newest `Approved { station: .Review, commit }` with the task's `head`. At Review with passing tests: state `.Active`, words "Tests passed, in review". At Merge without an approval of this commit it is `.Active` too.
- [ ] The count says what is true: "0 of 3 criteria complete", "Tests pass, review is running" at Review with passing tests, "All 3 criteria complete" only when all are `.Done`.
- [ ] Tests for each station, for a new commit after an approval, and for a review that sent it back. Correct the older tests that expect "complete" during the review, and name them in the report.
- [ ] `blood check`, `test`, `lint` for `pkg/engine` and `pkg/app`. Commit `fix: let agents pass several lines, and finish criteria only after review`.

### Task 5: The change view

**Files:** `pkg/app/change_view.blood`, `pkg/app/diff_view.blood`; new `pkg/app/diff_files_view.blood`, `pkg/app/diff_code.blood`, their `_tests`; `pkg/app/package.blood` (one line: `Dep { name: "syntax", source: .Blood }`); one scene each in `gallery`. After 1 and 2.

**Consumes:** `State.work`, `State.work_files`, `State.diff`, `Command.WatchWork`, `Msg.OpenFile`, today's `diff_files`, `DiffFile`, `DiffLine`; Blood's `syntax.start(language)` and `syntax.lex_line(mut lexer, line, mut out: Vec<syntax.Span>)`. **Produces:** `pub fn tone_runs(language: str, lines: Vec<str>) -> Vec<Vec<syntax.Span>>` in `diff_code`, which Task 6 uses too.

- [ ] **Which change.** At Build the live work, with "Not committed yet" above it. From Test on the committed change. A test for each station. No button that decides ever stands under live work.
- [ ] **`WatchWork`** goes out when the shown task, its station or the visibility of Change alters, and only then: the task's id while it is at Build and Change can be seen, else an empty string. Tests: opening another tool, closing the dock, changing the task and leaving Build each send exactly one.
- [ ] **File list** on top: path, added and removed lines, "new", "deleted", "renamed from". A press scrolls to the file. It takes at most a third of the height and scrolls by itself. A press on the path in a file's head sends `OpenFile`. A small button folds and unfolds the file, with its state in its name for screen readers. What is folded belongs to the task and survives a refresh.
- [ ] **Rows as plain data.** Turn files, folds and hunks into one flat `Vec<DiffRow>` with a fixed height for each kind. Draw it with `View.list`, so that only visible rows are declared. Work the rows out once for each new text or fold, in `update`, never in the drawing. `MAX_DIFF_LINES` and its message go. Test: 20,000 lines give 20,000 rows, and a scene of it declares fewer than 200 text nodes.
- [ ] **Colours** from `syntax`, by the file's ending. Lines of a hunk are read in order; removed and added lines each with a lexer of their own, so that a comment opened in one does not colour the other. Tones map to colours of `look.blood`; add at most four there, readable on the green and red ground (contrast 4.5 or more, with a test).
- [ ] **Long lines** scroll sideways together with the whole list, the line numbers stay. A tab counts as four spaces.
- [ ] **Speed.** Build a text of 53 files and 7,876 lines in a test. Turning it into coloured rows takes under 100 ms, one frame with a scroll step under 16 ms. Write both measured numbers into the report.
- [ ] Scenes `change-live`, `change-committed`, `change-folded`, `change-empty`. Commit `feat: show the change with files, folds and colours`.

### Task 6: Files

**Files:** new `pkg/engine/files.blood`, `pkg/app/files_*.blood` beside the file Task 1 made, their `_tests`; in `types`, `update` and the thread that Task 2 added for reading Git only the lines that join them. After 1 and 2.

**Produces** in `hades.engine`, each taking the folder as `root`:

```blood
pub enum FileText { Text { text: str }, TooLarge { bytes: u64 }, Binary { bytes: u64 } }
pub enum FileError { Outside, Gone, Changed { now: str }, Io { why: str } }
pub fn list_files(root: str) -> Vec<str>
pub fn read_file(root: str, path: str) -> FileText
pub fn save_file(root: str, path: str, before: str, after: str)
```

- [ ] **Safe paths, first of all.** Every path is relative to `root`. Refuse an empty path, an absolute one, `..`, a zero byte, and any part that equals `.git` without regard to case. Then resolve the file, or for a file about to be written its folder, with `std.sys.Fs.resolve`, and refuse it if it is not under the resolved `root` plus `/`. Only regular files are opened. Tests: `../x`, `/etc/passwd`, `.git/config`, `.GIT/config`, `a/../../x`, a link to a file outside, a link to a folder outside, a link inside to a file inside (allowed to read), a named pipe (must not hang), and a folder whose name only begins like the root's.
- [ ] **List** with `git ls-files -z --cached --others --exclude-standard` through today's `git_read`, without files that no longer exist. At most 50,000; above that say so.
- [ ] **Read:** over 2 MB `TooLarge`, a zero byte or text that is not UTF-8 `Binary`. Ask for the size before reading.
- [ ] **Save:** read the file again; if it is not `before`, fail with `Changed` and write nothing. Else write a new file in the same folder with the same permissions and rename it over the old one. If anything fails, the old file stays whole and the new one is removed. Through a link nothing is saved.
- [ ] **Engine decides, not the button.** The command to save names the task. The engine looks up the task and its station itself and refuses unless it is at Build. A test sends the command at Test, Review, Merge, for a finished task and for a project without a task.
- [ ] **Tree** from the flat list as plain data: folders first, then names, sorted without regard to case; open folders are remembered for each task; drawn with `View.list`. Changed files carry a mark from the change of the task. The search field finds by parts of the path, the file name first, at most 200. Arrow keys, Return and Escape work in it.
- [ ] **View:** colours with `tone_runs`, line numbers, `View.list`. The tree stands left of the file from 560 points on; below that, one of the two shows, with a button "All files".
- [ ] **Edit** with `View.editor_in` and `ui.SharedDocument`. Buttons "Save" (also Command-S) and "Stop editing". With unsaved text, another file, another task and Quit ask first: "Save", "Do not save", "Cancel". Off outside Build, with the sentence "Files can be changed while the task is at Build." or, without a task, "Open a task to change files."
- [ ] **Changed meanwhile:** an open file is read again when a tool step ends and when the window gets the focus. Without unsaved text the new version shows. With unsaved text the row "The agent changed this file." offers "Load the new version" and "Keep mine"; "Keep mine" makes the version on disk the new `before`.
- [ ] Scenes `files-tree`, `files-narrow`, `files-edit`, `files-conflict`, `files-locked`. Commit `feat: read and edit files in the dock`.

### Task 7: Terminal

**Files:** new `pkg/app/terminal_*.blood` beside the file Task 1 made, their `_tests`; `pkg/app/package.blood`, `pkg/app/main.blood`; in `types` and `update` only the lines that join them. After 1.

**Consumes** from Blood, and nothing written anew that these do: `ui.terminal.LocalSession` (`spawn_with_env`, `poll_read`, `send`, `flush_tx`, `resize`, `try_wait`, `wait_handle`, `kill_and_close`), `ui.terminal.PaneState` (`with_scrollback`, `feed`, `handle_input`, `tick`, `set_metrics`), `ui.terminal.view_pane`, `ui.terminal.PaneAction`, `View.on_input`, `ui.app.Shell.fd` and `Shell.at`. `apps/bterm/main.blood` shows how they fit together. Its windows, tabs, settings and worker threads are not wanted.

- [ ] **Numbers first.** Add the dependencies and draw one empty pane. Measure `blood check pkg/app`, the build and the size of the program before and after. If the build takes more than twice as long, write the numbers down and go on.
- [ ] **Shells live beside the window loop,** like `avatars` in `main.blood`, never in the log and never in a command to the engine. `terminal_shells.blood` keeps one for each key: the task's id, or the project's path without a task. It starts when Terminal is opened for the first time for that key, not before.
- [ ] **Start:** the program in `SHELL` if it is an absolute path to an existing file, else `/bin/sh`, as a login shell, in the task's folder or the project's. If that folder is missing: "This task's folder is gone." If the start fails: the reason and a button "Try again".
- [ ] **Loop:** `Shell.fd` wakes the window when the shell has output. Read at most 256 KB in one turn and declare another wake if there is more, so that `yes` never stops the window; test this with a fake session. Shells of tasks that are not on screen are read too, into their own state, and cause no drawing. While nothing happens, nothing wakes.
- [ ] **Input:** `View.on_input` on the pane's box, translated into `ui.terminal.PaneInput`. Text, IME, named keys, Control and Option chords, selection, copy, wheel, and paste with Blood's own question for risky text. Option-Command-1 to 7, Option-Command-B and Command-Q stay with Hades. Escape goes to the shell; in a filled window Hades keeps only Shift-Escape. The window's size sets rows and columns, at most once for each frame.
- [ ] **What the shell may not do.** Text from the shell never sets the clipboard, never opens an address by itself, and never becomes a title elsewhere in Hades. `PaneAction.CopyText` counts only as the answer to the person's own copy; one that comes from shell output is dropped. Test it with OSC 52.
- [ ] **Links:** a press with Command on `http` or `https` with the host `localhost`, `127.0.0.1` or `[::1]` sends `OpenAddress`; another `http` or `https` address opens in the person's browser; a path under the shell's folder sends `OpenFile` with the relative path; everything else does nothing.
- [ ] **End:** "The shell has ended." with a button "Start again". "Close the shell" in the head. When the task's folder goes, its shell ends first. If something other than the shell itself is in the foreground, closing it or quitting Hades asks: "A command is still running in the terminal. Stop it?" At the end every shell is ended with its whole process group. Test with a real `sleep` that no process is left.
- [ ] **Notice** the first time, one line above the shell, with a button "Got it", kept in the window's settings: "This is your own shell. Commands run with your rights, also code an agent wrote."
- [ ] Scenes `terminal-shell` (a pane fed with fixed text, no process), `terminal-ended`, `terminal-notice`. Commit `feat: a real terminal for each task`.

### Task 8: Browser

**Files:** new `pkg/app/browser_pane_*.blood` beside the file Task 1 made, `pkg/app/mac/webview.m`, their `_tests`; `pkg/app/package.blood`, `pkg/app/main.blood`, `scripts/run-app.sh` if the app's plist needs a line; in `types` and `update` only the lines that join them. After 1.

**Consumes:** `View.surface(key, slot, w, h)`; `ui.Scene.surface(slot) -> Option<SurfacePlacement>` (rectangle in window points, `visible`), reached with `Runner.with_window` after `Runner.next`; `mac/titlebar.m` as the example for a C function that Hades calls.

- [ ] **Proof first, in its own commit.** `webview.m` puts one `WKWebView` over the slot's rectangle in the window's content view. Show that it (1) loads a page from a local server started by the test script, (2) follows the dock's border, (3) hides under a menu, (4) takes the keyboard after a press and gives it back after a press on Hades, and (5) lets Option-Command-1 to 7, Option-Command-B, Command-L, Command-R and Command-Q through to Hades while it has the keyboard. Write what you saw. If one of the five cannot be done, stop there and report.
- [ ] **A service** `WebPane` with `place`, `load`, `back`, `forward`, `reload`, `stop`, `state` and `close`, like `TitleBar`, and a fake for tests. On other systems every call does nothing and `works()` is false; the pane then shows "Open in your browser" only.
- [ ] **Addresses** in Blood, `pub fn clean_address(typed: str) -> Option<str>`: `localhost:3000`, `127.0.0.1:8080/x` and `[::1]:5173` get `http://`, another host gets `https://`, a full `http` or `https` address stays. Everything else is refused with "Only web addresses that begin with http or https can be opened.": `file:`, `javascript:`, `data:`, `about:`, other schemes, an address with a user name or password in it, spaces, control characters, and more than 2,048 bytes. A test for each.
- [ ] **The page is a stranger.** In `webview.m`: a navigation policy that allows only `http` and `https` (frames inside a page also `about:blank`, `about:srcdoc`, `blob:` and `data:`), and never hands another scheme to the system; no downloads; a new window opens in the same pane if its address is allowed; camera, microphone and motion refused; no file chooser; no script message handler and no user script, so that a page has no way into Hades; a bad certificate is an error, never a question; no inspector unless Hades is built for development. Cookies in a store of Hades's own. A rule list that blocks the address of Hades's accounts server, for pages and for everything they load.
- [ ] **Bar:** back, forward, reload or stop, the address field, "Open in your browser". Command-L goes to the field, Return loads. The field shows the real address of the page at all times, but never while the person types in it. Errors in plain words: "Nothing answers at localhost:3000. Is the server running?" Text and titles from a page are cut to 200 characters and shown as text only.
- [ ] **When it hides:** whenever Browser is not on screen, a menu, dialog, tooltip or dragged tab lies over the dock, or the window changes to another screen of Hades. Work it out in one function of `State` with a test for each case. A page of another project is never shown: each project keeps its own last address in `workspaces.json`, and changing the project loads it.
- [ ] Scenes `browser-empty`, `browser-error`, `browser-elsewhere`. Commit `feat: a browser in the dock`.

### Task 9: Reviews

- [ ] After each round: one review of the whole difference against design and plan, one of safety.
- [ ] Every finding fixed with a test. All packages uncached. Every new scene looked at in both sizes. A real start on a temporary data folder.
- [ ] The list in section 10 of the design, point by point.
