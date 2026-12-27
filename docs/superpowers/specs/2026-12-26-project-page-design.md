# The project page and the line at the bottom

- **Date:** 2026-12-26
- **Status:** design approved by the person on 2026-12-26 after a drawing; this text waits for their review
- **Built after** GitHub Task 6 (looking), because both change the sidebar, the middle and the window's data.
- **Works when** a person who opens a project with years of work in it sees at once what it is, what happened last and what is in the way, and can tell from any screen where every task stands.

## 1. What is wrong today

- A project without a task shows one sentence and a button, however much work is in it.
- The top bar says **Hide tools** while no tool is on show. `view.blood` draws the tools only when a task is open.
- Changed files that are not committed are found out at the very end: agents never see them, and the merge waits with "main is checked out in FOLDER with uncommitted changes".

## 2. Decided with the person

| Question | Answer |
|---|---|
| The empty middle | A page about the project |
| Status at a glance | A bar at the bottom of the window, on every screen of a project |
| Pressing it | A small panel right above the part that was pressed, not a window over everything |
| Tools without a task | **Files** and **Terminal** for the project's own folder |

## 3. The project page

It takes the middle whenever a project is open and no task is. With a task open, a press on the project's tab at the top leads to it; the task keeps running.

**Changed on 2026-12-27**, after the person used 0.1.3: the page stood in the top left corner of a large window and stayed empty for a while. It is now up to 1440 points wide, in the centre of a wider middle. **New task** stands at the right end of the name's line. From 920 points of content there are three columns, **Latest work**, **Pull requests** (whole titles, a failed check in red) and **What Hades found**; without pull requests or with less room two, as below. As many commits show as fit, from 5 to 12. Before the first answer grey bars stand where the commits will be. A project is looked at once even when the window is not in front, and its last commit is told before Git's slower status.

From top to bottom, left-aligned:

1. **Name** of the folder in the heading typeface, and one sentence below: the first plain sentence of the readme, at most 160 letters. No readme, no line.
2. **What is in the way**, in the red box, only when something is:
   - "3 changed files are not committed. Agents start from the last commit, so they will not see them, and a merge into main waits until they are committed or put aside." with **Show them**, which opens the panel of section 4. Files that Git does not know yet are counted apart and in grey: "2 new files are not in Git." They do not stop a merge.
   - The branch that is checked out is not the one tasks go into: "You are on fix-login. New tasks start from it."
   - No model is connected: today's words and **Connect a model**.
3. **New task**, the only red button.
4. Two columns, one below the other when the middle is under 560 points:
   - **Latest work:** the last five commits: first line, how long ago. Hades' own merges look like all others. The author stands there only when there is more than one author among them. **Show all** opens a list of the last 200 in the same place; a press on a commit shows its change in the Change tool.
   - **What Hades found:** Written in (up to three languages by the number of files), Files, Tests (the command), Runs with (the command kept for this project), GitHub ("2 pull requests", "Not on GitHub", or **Connect GitHub**). A line without an answer is left out; nothing says "unknown".

**Everything comes from the last commit and from Git, never from an agent, and costs no tokens.** No program of the project is started for it. The test command is only read, from `package.json`, `Cargo.toml`, `go.mod`, `Package.swift`, `pyproject.toml` or `blood.toml` at the top of the project, and offered as the usual one in a new task's spec.

All text from the project is made safe like text from outside: one line, cut, no control or direction marks.

**A project with no tasks yet and one with finished tasks look the same.** "Pick a task to see where it stands" goes away.

## 4. The line at the bottom

One bar, 44 points high with an edge above, on every screen of a project: the page, a task, a pull request, a new task, and also when a tool fills the window. It is not there in setup, in Settings and without a project.

| Part | Says | Pressed, it shows |
|---|---|---|
| Left | The branch, and in red "3 not committed" | The changed files with their added and removed lines, the new ones, and "1 commit is not at GitHub yet" |
| Middle | The six stations joined by a line, the number of tasks in each. White is work going on, red is waiting for the person, an empty ring is nothing | The tasks at that station with who has them. A press on one opens it |
| Right | "48,210 tokens today", with a limit "48,210 of 200,000" | What each teammate used today, and the limit |

- The stations are the ones every task page shows, with the same words and signs. This is the picture of Hades: the whole line at one look.
- A station is red when at least one task there waits for the person, also when others at it are at work. The number counts all of them.
- The stations count the tasks of **every project with a tab**, not only the one on show (changed 2026-12-27 after the first real use: a task in another project waited and nothing said so). The panel names the project of each task, and a press on one goes to that project and opens it. A project whose tab is closed is left out.
- **A button with a red edge left of the tokens says what waits for the person**: "Needs you: Choose the colours, period". One press opens that task, also in another project. With several it says how many and leads to one behind another tab first. The task on show is not counted. With less room it says "2 need you", then only the number.
- **While the window is not in front**, the system tells it once when a task begins to wait: "Choose the colours needs you, in period". A click on it opens the task.
- Tasks **On GitHub** count at Merge; the panel names their number.
- The panel is at most 320 wide and 360 high and scrolls inside. Another press on the same part, Escape or a press elsewhere closes it, and the focus goes back to the part. One panel at a time. It never covers the bar.
- The panel of files is for looking. Hades does not commit, put aside or throw away the person's own changes. It says "Commit them in the Terminal or in your editor."
- Narrow windows: under 900 points the station's words go and the rings stay, with the word as tooltip; under 700 the right part shows only the number.
- Each part is a button with words for a screen reader: "Build, 2 tasks", "Merge, 1 task, waiting for you".
- Nothing blinks. A number that changes fades over once, and not with Reduce Motion.

## 5. Tools without a task

- The tools show for the project itself with **Files** and **Terminal**. **Browser** joins them when the project's app runs. **Spec, Change, Tests** and **History** belong to a task and are left out; Change appears when a commit was pressed.
- Tools are closed on the project page until the person opens them, and each project remembers this apart from the setting for tasks. The button always says what it will do.
- **Files** shows the project's own folder as it is now. In this first version it only shows: the button **Edit** is not there. Writing into the person's own folder needs its own thought about files open in another editor.
- **Terminal** opens the person's shell in the project's folder. It is theirs, with all their rights, as today; no agent reads or types there. Its head says "Your project, not a copy".
- The two tools keep one state for each project and one for each task. Changing between them loses neither a running shell nor the place in a file.

## 6. How it works inside

- A plain struct `ProjectLook { repo, name, about, branch, base, changed: Vec<ChangedFile>, fresh: u64, commits, languages, files, tests, ahead }` is made by `pkg/engine/project_look.blood` on the work thread, with Git's read commands and `GIT_OPTIONAL_LOCKS=0`, so nobody's `git commit` ever has to wait for Hades.
- When: on opening a project, when the window comes to the front, after a merge, and every 10 seconds while the window is in front, but only `git status` and HEAD then. The rest is read again only when HEAD moved. The window never waits for it: the last answer stays until the next.
- A look stops after 5 seconds and says "This project is large. Changes are looked at when you ask." with **Look now**; the ten seconds then pause for it.
- `pkg/app/project_page.blood`, `bottom_line.blood` and `bottom_panel.blood` draw. Which station counts what is a pure function `line_counts(tasks)` that the sidebar's groups use, too, so that both can never say different things.
- Tokens for each teammate today come from the log, which has them already.

## 7. When something goes wrong

- The folder is gone or Git cannot read it: the page says so with the path and **Open another project**. The bar shows the stations and leaves the branch out.
- No Git on this computer: the advice of the first start.
- A commit or a readme with strange letters, a file name with a line break: shown as one safe line.

## 8. Not now

Committing from Hades, changing branches, graphs over time, searching the history, editing in the project's own folder, a page over several projects.

## 9. Tests

- In Blood: `line_counts` for every station and state against the sidebar's groups; the look at a project without commits on a branch, with 0, 1 and 20,000 changed files, with renamed files, submodules and odd names; that it changes no byte in the project, also not the index; that a look at a large project ends in time.
- With a real pointer at 1080 x 700 and 1360 x 860: each part of the bar, its panel, closing in all three ways, the tools button on the page and in a task, a long branch name, 200 tasks.
- By hand on the Mac and on Omarchy with a real project, both pictures side by side.
- Drawing the bar takes less than one millisecond with 500 tasks.
