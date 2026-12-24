# Hades: the workbench

Date: 2026-12-24. Status: approved. Nothing in it is built yet.

This replaces section 5 (Panels) of `2026-12-24-hades-panels-design.md`, and these rules from its section 4:
"with one project there are no tabs", tabs at the side, and "Files is read only, Terminal is not a shell".
The look, the event log, the six stations and the safety rules stay, except where section 8 says so.

## 1. Purpose

A person can do the whole job inside Hades: see which project they are in, watch the change grow, read and
edit files, run commands and look at the result in a browser. The tools always stand in one place, on the right.

## 2. What is wrong today

Checked in the code, in pictures of the screens, and in the log of the first real task (lol-game, "Redesign").

| # | What the person sees | Why | Where |
|---|---|---|---|
| 1 | Change is empty during the whole Build | Hades only shows committed work, and it commits once, when Build ends. In the real task the only commit came with the last Build event | `Desk.show_change` in `desk.blood`, `diff_text` in `commit.blood` |
| 2 | Pressing Change opens Spec instead | While the change is empty, the Change tab is redirected to Spec | `draw_change` in `change_view.blood` |
| 3 | No project tabs | They are hidden until a second project is open. The person has one | `draw_top_projects` in `tabs_view.blood` |
| 4 | With two projects, the tabs touch the window's top edge and lie across the task list's border | They are laid over the window at a fixed place, not part of the layout | `tabs_view.blood` |
| 5 | Nobody finds the panels | One icon without words opens a list. Nothing on screen says that panels exist | `panels_menu.blood` |
| 6 | Tests and History exist twice | They are tabs inside Change and also panels of their own | `panels_menu.blood`, `change_view.blood` |
| 7 | No browser, terminal or files | Files, Terminal and Plan have names but say "not built yet". A browser has not even a name | `draw_named` in `panels_view.blood` |
| 8 | The change is hard to read | No list of files, no colours for code, long lines wrap. The real change has 53 files and 7,876 lines of patch, and the view stops at 5,000 | `diff_view.blood` |
| 9 | Every criterion is crossed out, "All 3 criteria complete", while the review still runs | One passing test run marks all of them as done | `spec_verdict` in `spec_view.blood` |
| 10 | Red alarm cards for steps the agent already got past | Each failed command gets a "Needs attention" card and says the same thing twice. 6 of 259 finished tool steps failed, and none of them stopped the task | `draw_failure` in `session_view.blood` |
| 11 | Agents fail at things that should work | In the sandbox every `cat <<EOF` fails: "cannot create temp file for here document". Reproduced outside Hades | `run_job` in `sandbox.blood` |
| 12 | What a command answered cannot be read | A successful step shows only its first 200 characters, never its output | `session_lines` in `session_view.blood` |
| 13 | Hades used about 45% of a processor core while an agent worked | Most sampled time goes to drawing, and much of that to measuring text again | `draw_log` in `session_view.blood` |
| 14 | The six stations take a quarter of the height above the tools too | The task's head spans the whole window | `view.blood` |

## 3. The window

```
+--------------------------------------------------------------------------+
| o o o   [lol-game x] [tidepool x] [+]                     [dock] (you)   |  top bar
+-----------+-------------------------------+------------------------------+
| New task  | Redesign        Stop  ...     | Spec Change Files Terminal ..|  dock tabs
|           | o---o---o---o---o---o         +------------------------------+
| Tasks     |                               |                              |
|           | what the agent says and does  |  the open tool               |
|           |                               |                              |
| Settings  | [ Message to the agent    ^ ] |                              |
+-----------+-------------------------------+------------------------------+
```

- **Top bar**, 40 points high, across the window. Project tabs always show, also with one project. `+` opens
  a project. A tab has the folder's name, a red dot when a task there needs the person, and a close button.
  On the right are the button that opens and closes the dock, and the account.
- **Sidebar** on the left: the tasks of the open project, New task and Settings. It can be folded.
- **Middle:** the task's head, its six stations and the session with the message box. The head is only as
  wide as the middle, so the dock reaches from the top bar to the bottom.
- **Dock** on the right: the tools as tabs. This is the panel system.

Sizes: sidebar 268 (least 220), middle least 420, dock 46% of the rest (least 360). If they do not fit, the
sidebar folds first, then the dock closes. At 1080 x 700 with everything open: 220, 420 and 440.

## 4. The dock

- Tabs, in this order: **Spec, Change, Files, Terminal, Browser, Tests, History.** Each tool exists once.
  Where the words do not fit, tabs show their icon, and the open one keeps its word. Every icon has a tooltip.
- A tab can be dragged to another place in the row, or to the lower half of the dock. Then the dock has two
  groups, one above the other, for example Browser above Terminal. Never more than two.
- The border to the middle and the one between the groups can be dragged. A tool can fill the window, and
  Escape or the same button brings it back.
- Shortcuts: Option-Command-1 to 7 open a tool, Option-Command-B opens and closes the dock. The worker checks
  first that they are free on macOS and in Blood.
- The dock never changes the open tab by itself once the person has chosen one for this task. Until then it
  shows Spec during Spec and Plan, and Change from the first changed file on.
- A tab can carry a small sign: the number of changed files on Change, a red dot on Tests after a failure.
- Each project remembers its dock. An old layout file loads as the standard dock and keeps the sidebar's width.

**What goes:** rows, panels for single agents, and panels at any place. They are the reason it is unclear
where a thing is. The dock keeps moving, resizing, stacking and filling the window.

## 5. The tools

### Change

- During Build it shows the files as they are now, new ones too, against the point where the task left its
  base branch. It says **Not committed yet**. It refreshes at most every 2 seconds, and only while the task
  is at Build and Change is visible. Its badge refreshes when a tool step ends.
- From Test on it shows the committed change, as today. **Approval always means the commit**: live work can
  never be approved. The Merge button and "Send back" stay as they are.
- Reading the live change must not touch the worktree's own index. It uses a temporary one.
- Diffs run on a thread of their own, so Stop never waits for Git.
- On top a list of files with added and removed lines. A press jumps there. Each file can be folded.
- Code has colours, from Blood's own `syntax`. Long lines scroll sideways. Only visible lines are drawn, and
  the 5,000-line limit goes.
- A press on a file's name opens it in Files.

### Files

- A tree of the task's folder, or of the project when no task is open. Changed files are marked. A search
  field finds files by name.
- A file opens with colours and line numbers. **Edit** switches to an editor. Blood's editor has no colours
  yet, so code is plain while it is edited.
- **When editing is allowed:** only while the task is at Build. An edit at Test, Review or Merge would leave
  uncommitted work, and the task would stop there. The button then says why it is off. The project's own
  folder, without a task, is read only.
- If the agent changed the file meanwhile, nothing is overwritten. The person chooses **Load the new version**
  or **Keep mine**.
- Never a file outside the folder, also not through a link, and never `.git`. Files over 2 MB and binary
  files show their size only.

### Terminal

- A real shell: the person's own, in the task's folder, or in the project's folder without a task. One for
  each task. It goes on while another tab or task is open.
- Built from Blood's `ui.terminal` and `pty`. Its app `bterm` is the example to follow.
- It ends when the person closes it, when the task's folder is removed, or when Hades quits. If something is
  still running, Hades asks first.
- It is the person's: **agents can neither read it nor type into it**, and nothing from it goes into the log.
- It is not sandboxed. A command such as `npm run dev` runs code the agent wrote with the person's rights, as
  in any editor. The first time, one line above the shell says so.
- A press on a `localhost` address opens it in Browser. A press on a file path opens it in Files.

### Browser

- An address field, back, forward, reload, and **Open in your browser**. Each project remembers its last address.
- On a Mac it is the system's web view, placed in the space Blood keeps for native views. Other systems show
  **Open in your browser** until they get their own.
- Only `http` and `https`. No downloads, camera, microphone or location. Its cookies are apart from Safari's.
  A page has no way to reach Hades, its log or its keys.
- A native view lies above everything Hades draws. While a menu, a dialog or a dragged tab is over it, it hides.

### Spec, Tests, History

- **Spec** crosses out a criterion only when the reviewer has approved. Before that it says "Tests passed, in
  review" in blue, and the count says what is true, such as "Tests pass, review is running".
- **Tests** and **History** stay as they are, once each.

## 6. The session

- A failed step the agent got past is one quiet amber line. A press opens its output. The red card with
  **Ask to fix** appears only when the task has stopped because of it.
- Every command and file step opens to show its whole input and the output that was kept.
- File paths open in Files.
- Lines that did not change are not measured again.

## 7. The sandbox

- Multi-line input works. Tried: `/bin/sh` and `/bin/bash` fail with only the private folder writable, while
  `/bin/zsh` with `TMPPREFIX` in the private folder works. The worker checks that zsh in its `sh` mode runs
  today's commands the same way, or finds a narrower fix for `sh`.
- `/tmp` stays closed. The agent's instructions name `$TMPDIR`, and say that Git is not available.
- No other rule is loosened. All sandbox tests that are there still pass.

## 8. How it is built

- `hades.panels` becomes smaller. It holds sidebar, dock, groups and tabs as plain data and works out
  rectangles. It draws nothing. Its random-order tests are kept for the new rules.
- Each tool has its own files, its own part of the state and its own messages: `change_*`, `files_*`,
  `terminal_*`, `browser_*`. Task 1 puts all of them in place empty, so later tasks do not edit the same files.
- Files, shells and web views stand behind services, so that Windows and Linux can get their own.
- The log and `hades.core` do not change.

## 9. Work packages

DeepSeek writes the code through opencode, one agent for each package, each in its own worktree. The main
session writes each task, reviews and tests each result, and merges. Every agent runs
DeepSeek `v4.1-flash` (1214) at max effort.

| # | Package | Files it owns | Agent | After |
|---|---|---|---|---|
| 1 | Window: top bar, sidebar, dock, old layouts | `pkg/panels`, `view`, `panels*`, `tabs_view`, `head_view`, `types`, `update` | v4.1-flash | |
| 2 | Live change in the engine, on its own thread | `commit`, new `live_change`, `desk`, `main` | v4.1-flash | |
| 3 | Session: quiet failures, open steps, less drawing | `session_view`, `follow` | v4.1-flash | |
| 4 | Sandbox input, and an honest Spec | `sandbox`, `prompts`, `spec_view` | v4.1-flash | |
| 5 | Change view | `change_view`, `diff_view` | v4.1-flash | 1, 2 |
| 6 | Files | new `files_*` in app and engine | v4.1-flash | 1 |
| 7 | Terminal | new `terminal_*` | v4.1-flash | 1 |
| 8 | Browser | new `browser_pane_*`, `mac/webview.m` | v4.1-flash | 1 |

Packages 1 to 4 run side by side, then 5 to 8. If 2 or 3 needs a line in `types` or `update`, it says so in
its report and the main session adds it while merging. After each round there is one review of the code and
one of safety, and a real start of Hades.

**Disk:** 4.5 GB is free. A worktree with its cache takes 1.0 to 1.4 GB, so four at once do not fit safely.
The caches of three merged worktrees (`charon-client`, `charon-screens`, `hades-task-2`) hold 3.5 GB and can
be built again. Without that space, two agents work at once.

## 10. Done when

- With one project open its tab shows. With two, the tabs overlap nothing at 1080 x 700 and 1360 x 860.
- An agent edits a file during Build, and Change shows it within 3 seconds, marked as not committed.
- Pressing any dock tab opens that tool, also when it is empty.
- In one run on a real project: read a file, edit it at Build, start its dev server in Terminal, press the
  address and see the page in Browser, all without leaving Hades.
- `cat <<EOF` works for agents, and every older sandbox test passes.
- The real 53-file change scrolls at 16 ms or less for each frame. Hades uses under 5% of a core with nothing
  running, and under 15% while an agent works.
- No criterion is crossed out before the review approved.
- Every new screen is looked at in both sizes. All tests, checks and lints pass without the cache.

## 11. What is left after this

| Part | State |
|---|---|
| A real task from Spec to Merge | The first one reached Review on 2026-12-24. None has merged yet |
| Avatars of people and agents in tabs, tasks, stations and files | Designed, not built |
| Live teammates | Sign-in and teams exist. Presence needs its own design |
| Panels made by agents | Designed, not built. They become dock tabs |
| Claude Code as an agent | Wanted, not designed |
| Windows and Linux | Blood supports them. Hades's sandbox, key storage and web view are Mac only |
| Phone app | Not started |

Not in this design: agents that use the browser, several shells for one task, colours while editing, and
language servers.

## 12. Risks

- The web view is the least certain part. Package 8 starts with a small proof: a page in the dock that
  resizes, hides under a menu and takes the keyboard. If that fails, it reports before going on.
- Blood's terminal is large. If it slows the build or the window too much, package 7 reports numbers first.
- Removing free panels throws away work that was finished today. It is in Git if it is ever wanted back.
