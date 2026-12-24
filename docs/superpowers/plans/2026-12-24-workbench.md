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

**Files:** `change_view`, `diff_view`, new `diff_files_view`, `diff_code`. After 1 and 2. Design section 5, Change: the file list, folding, colours from `syntax`, sideways scrolling, only visible lines drawn, "Not committed yet", `WatchWork` while it is visible.

### Task 6: Files

**Files:** new `files_*` in `pkg/app` and `pkg/engine`. After 1. Design section 5, Files.

### Task 7: Terminal

**Files:** new `terminal_*` in `pkg/app`. After 1. Design section 5, Terminal.

### Task 8: Browser

**Files:** new `browser_pane_*` in `pkg/app`, `mac/webview.m`. After 1. Design section 5, Browser. Begins with the proof of section 12.

The steps of tasks 5 to 8 are written when task 1 is merged, against the code it leaves.

### Task 9: Reviews

- [ ] After each round: one review of the whole difference against design and plan, one of safety.
- [ ] Every finding fixed with a test. All packages uncached. Every new scene looked at in both sizes. A real start on a temporary data folder.
- [ ] The list in section 10 of the design, point by point.
