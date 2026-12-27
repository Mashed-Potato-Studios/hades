# Project page and bottom line Implementation Plan

> **For agentic workers:** you get one task from this plan. Read "Global Constraints", "What was tried by hand", "How it hangs together" and your own task. The design is `docs/superpowers/specs/2026-12-26-project-page-design.md` and is binding. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A person who opens a project with work in it sees at once what it is, what happened last and what is in the way, and sees from any screen where every task stands.

**Architecture:** `pkg/engine/project_look.blood` reads the project with Git and returns plain values. The work thread asks it and tells the window. `pkg/app/line_counts.blood` counts tasks for the bar and the sidebar. The page, the bar and its panels only draw what the window already has.

**Tech Stack:** Blood 0.0.21, `/usr/bin/git`.

## Global Constraints

- "Global Constraints" and "Lessons about Blood" of `2026-12-25-ai-team-step-1.md` hold here too, except the report's place: `/tmp/hades-release/NAME.report.md`. **The app is built before every commit that touches `pkg/app`.**
- Looking changes no byte in the project, also not `.git/index`, starts no program of the project, asks no model and costs no tokens.
- All Git runs through `hades.engine.git_raw_going`. It already sets `GIT_OPTIONAL_LOCKS=0` and switches hooks and the file monitor off. Every `diff` and `show` gets `--no-ext-diff --no-textconv`. A name that comes from the project goes to Git after `--` and with `GIT_LITERAL_PATHSPECS=1`; a commit is only ever an ID of 40 or 64 hex digits.
- Text from the project (names, first lines, authors, readme, branch) is made one safe line with the functions of `charon.core` before it leaves `project_look.blood`, and cut there. The true path is kept beside the shown one where a press needs it.
- No line says "unknown". What Hades could not find out is left out.
- `types.blood`, `update.blood`, `main.blood` and `desk.blood` get one variant or one field each. New files stay under 400 lines.
- The words in the design are exact. No Mac words in lines that hold for every system.

## What was tried by hand, 2026-12-26

Git of Apple's tools, in a project with odd names, and on Hades itself (about 400 files, each command under 20 ms). The index had the same time and size afterwards.

- `status --porcelain=v2 --branch -z --untracked-files=normal` gives entries that end in a zero byte:
  - `# branch.oid ID` (or `(initial)` when there is no commit), `# branch.head NAME` (or `(detached)`), and only with an upstream `# branch.upstream origin/NAME` and `# branch.ab +102 -0`.
  - `1 XY sub mH mI mW hH hI PATH`: eight fields, then the path, which may hold spaces.
  - `2 XY sub mH mI mW hH hI R100 NEW`, and **the old name is an entry of its own right after it.** Whoever forgets this reads the old name as a line of status.
  - `u XY sub m1 m2 m3 mW h1 h2 h3 PATH` for a conflict. `? PATH` for a new one; a whole new folder is one entry that ends in `/`. A name can hold a line break.
- `diff --no-ext-diff --no-textconv --numstat -z HEAD --` gives `ADDED<TAB>REMOVED<TAB>PATH` and a zero byte. For a renamed file the path is empty and two more entries follow, old and new: `0<TAB>0<TAB>` `src/a b.js` `src/c d.js`. A file that is not text has `-` for both numbers.
- `log -5 -z --format=%H%x1f%an%x1f%at%x1f%s HEAD --` gives one entry for each commit with byte 31 between the fields.
- `ls-tree -r -z --name-only HEAD` lists the files of the last commit. `ls-tree -z -l HEAD` gives the top of the project with sizes, so a readme's size is known before it is read.

## How it hangs together

```blood
// pkg/engine/project_look.blood
@derive(Eq, Show)
pub struct ChangedFile { pub path: str, pub shown: str, pub added: Option<u64>, pub removed: Option<u64>, pub conflict: bool = false }
@derive(Eq, Show)
pub struct LastCommit { pub id: str, pub title: str, pub author: str, pub at_s: u64 }
/// What `git status` alone can say. Cheap enough for every ten seconds.
@derive(Eq, Show)
pub struct ProjectNow {
    pub head: str = ""            // empty before the first commit
    pub branch: str = ""          // empty between branches
    pub changed: Vec<ChangedFile> = []   // the first 200; the numbers below count all
    pub changed_total: u64 = 0
    pub fresh: Vec<str> = []      // the first 200, already safe to show
    pub fresh_total: u64 = 0
    pub ahead: Option<u64> = .None       // none without an upstream
}
/// What belongs to one commit. Read again only when HEAD moved.
@derive(Eq, Show)
pub struct ProjectFacts {
    pub head: str = "", pub name: str = "", pub about: str = ""
    pub commits: Vec<LastCommit> = []    // five
    pub languages: Vec<str> = []         // up to three
    pub files: u64 = 0
    pub tests: str = ""                  // a command, or empty
}
pub enum LookError { TooSlow, Gone { why: str }, NoGit { why: str } }
pub fn project_now(repo: str, keep_going: () -> bool) -> ProjectNow … fails { LookError }
pub fn project_facts(repo: str, head: str, keep_going: () -> bool) -> ProjectFacts … fails { LookError }
pub fn project_commits(repo: str, head: str, most: u64, keep_going: () -> bool) -> Vec<LastCommit> … fails { LookError }
pub fn commit_patch(repo: str, id: str, keep_going: () -> bool) -> str … fails { LookError }

// pkg/engine/day.blood
pub struct UsedBy { pub actor: hades.core.Actor, pub tokens: u64 }
pub fn used_today_by() -> Vec<UsedBy>   // most first; the sum is used_today()

// pkg/app/line_counts.blood
pub struct StationCount { pub station: hades.core.Station, pub tasks: Vec<str>, pub waiting: bool, pub working: bool }
pub fn line_counts(tasks: Vec<hades.core.Task>) -> Vec<StationCount>   // always six, in the order of the line

// pkg/app/project_state.blood: `State.project: ProjectState`, `Msg.Project(ProjectMsg)`, `News.Project(ProjectNews)`, `WorkJob.Project(ProjectAsk)`
```

`ProjectAsk` is one of `Look { repo, front }`, `Now`, `Commits`, `Patch { id }`. `ProjectNews` is one of `Now { repo, now }`, `Facts { repo, facts }`, `Commits { repo, list }`, `Patch { repo, id, text }`, `Trouble { repo, what }`. Every answer names its project, and the window drops one for another project.

## Order

Task 1 needs nothing. Task 2 touches the sidebar and the window's data, so it starts from a branch that has GitHub Task 6. Tasks 3 and 4 need 1 and 2 and must not run at the same time, because both change `view.blood`. Task 5 comes last.

---

### Task 1: Looking at a project (engine)

**Files:** create `pkg/engine/project_look.blood`, `pkg/engine/project_look_tests.blood`; modify `pkg/engine/day.blood`, `day_tests.blood`.

- [x] **Step 1: Failing tests** in temporary repositories with a `HOME` of their own:
  - no commit yet: `head` is empty, no failure; between branches: `branch` is empty; one commit, five, seven (five come back, newest first).
  - 0, 1 and 300 changed files: 200 in the list, 300 in the total. Changed, staged, deleted, renamed, in conflict, not text. A renamed file is one entry, and the next entry after it is right.
  - names with a space, `ä`, `[`, a leading `-`, a line break, and U+202E: `path` is the true one, `shown` is one line without control or direction marks.
  - new files, and a new folder with 1,000 files is one entry.
  - with an upstream one commit ahead: `.Some(1)`; without: `.None`. Use a bare repository in the same temporary folder.
  - **nothing in the project changed:** names, sizes, times and bytes of all files, also below `.git`, are the same before and after every function.
  - a `.gitattributes` with `diff=evil` and a `diff.evil.textconv` and `diff.external` in `.git/config` that would each write a file: the file is not there afterwards.
  - `keep_going` that turns false: `TooSlow`, and no child process is left. A folder that is gone: `Gone`. A folder without Git: `NoGit`.
  - `commit_patch` refuses everything that is not 40 or 64 hex digits, also `HEAD` and `--output=x`; the first commit of a project has a patch; a merge shows its change against its first parent (`-m --first-parent`).
- [x] **Step 2: `project_now`** as tried above. Added and removed lines are asked only when something changed and at most 500 files did; otherwise they are `.None`.
- [x] **Step 3: `project_facts`.**
  - `name` is the folder's last part.
  - `about`: `README.md`, `README`, `README.txt`, `README.rst`, `readme.md` at the top, the first that exists, at most 256 KB, read with `git cat-file blob ID` from the last commit. The first paragraph that is plain text: no heading, picture, badge, HTML, list, table, quote or code. Links become their words, `*`, `_` and `` ` `` go away. Up to the first `. `, `! ` or `? `, else cut at 160 letters with "…".
  - `languages` by file ending, by number of files, at most three; a fixed list of about 30 endings; files under `node_modules`, `vendor`, `dist`, `build`, `target`, and lock files do not count. Data and text (JSON, YAML, Markdown) are not languages.
  - `tests`: the first of `package.json` with `scripts.test` that is not npm's own "no test specified" (`npm test`, or `pnpm test`, `yarn test`, `bun test` when that lock file is there), `Cargo.toml` (`cargo test`), `go.mod` (`go test ./...`), `Package.swift` (`swift test`), `pyproject.toml` that names pytest (`pytest`), `blood.toml` or `package.blood` (`blood test`). Files at the top only, at most 256 KB, from the last commit. `package.json` is read with `std.Json`; a broken one is no answer and no failure. The script's text is never shown or run here.
- [x] **Step 4: `project_commits`** with at most 200, and `commit_patch` with at most 8 MB, cut at the end of a line with a last line that says so.
- [x] **Step 5: `used_today_by`** with one question to the database, grouped by `actor_kind, actor_id`. Its test checks that the sum is `used_today()`.
- [x] **Step 6:** `blood check`, `blood lint`, all tests of `pkg/engine`, format, commit `feat: look at a project with Git`.

Done on 2026-12-26. Tried on real projects: 40 ms on Hades, 95 ms with 60,000 files. The first step of Task 2 closes what is left.

### Task 2: Counting the line, and the window's data

**Files:** create `pkg/app/line_counts.blood`, `pkg/app/project_state.blood` and their tests; modify `work.blood`, `tasks_view.blood`, `types.blood`, `update.blood`, `main.blood`, `desk.blood`.

- [x] **Step 0:** `project_facts.blood`: a paragraph of the readme is cut at 4,096 bytes, at the end of a letter, before links and marks are taken out of it. `strip_links` looks for the closing bracket anew for each opening one, so 256 KB of `[` would keep the work thread busy for ages. Test with such a readme: under 50 ms.
- [x] **Step 1: Failing tests for `line_counts`:** six entries for no task; each station with a task that waits, works, is queued, paused, merged and cancelled; **OnGitHub** counts at Merge; finished tasks count nowhere; two at one station of which one waits is `waiting`; parts of a goal count at their own station and an approved goal itself does not, because its parts stand for it; a goal waiting for its approval counts at Spec. One test makes every combination and checks that a task the sidebar shows under "Waiting for you" is at a station that is `waiting`, and that every unfinished task is counted once.
- [x] **Step 2:** `line_counts` uses the same `needs_person`, `task_finished` and `goal_approved` as `task_groups`. No second rule.
- [x] **Step 3: Failing tests for the timing,** as a pure function `next_project_look(now, state) -> Option<ProjectStep>`: at once for a new project; at once when the window comes to the front, and when a task was merged; every 10 seconds in front; never while the window is behind; facts only when `head` differs from the last facts; after `TooSlow` nothing by itself until **Look now**.
- [x] **Step 4:** the work thread runs it. File jobs, pictures and the open task's change go first; a look has 5 seconds in all and stops early when such a job arrives, then begins again after it.
- [x] **Step 5:** `ProjectState` keeps the last answer for each open project until the next one comes, so that changing projects shows something at once. An answer that says the same causes no new frame.
- [x] **Step 6:** the form for a new task offers the branch that is checked out now, and `facts.tests` as the usual test command when the project has none kept. Words the person typed are never replaced.
- [x] **Step 7:** the day's tokens come with the teammates' shares.
- [x] **Step 8:** check, lint, build, tests, commit `feat: the window knows the open project`.

### Task 3: The project page

**Files:** create `pkg/app/project_page.blood`, `project_page_tests.blood`; modify `view.blood`, `welcome_view.blood` (only what is left for a window without a project), `titlebar.blood`, `gallery.blood`.

- [x] **Step 1: Failing tests** with a pointer: the page is there when a project is open and neither a task nor a pull request is; a press on the open project's tab leads from a task to the page and the task goes on; **New task**, **Show them**, **Connect a model**, **Show all**, a commit, **Connect GitHub** and **Look now** each do their thing, also with the keyboard.
- [x] **Step 2:** draw section 3 of the design, in its order, at most 720 wide. Before the first answer the name, **New task** and nothing else are there; no spinner, and nothing jumps when the rest comes in below.
- [x] **Step 3:** the red box with the exact sentences. "1 changed file is not committed." and "1 new file is not in Git." for one. The branch in the sentence about merging is the project's own.
- [x] **Step 4:** two columns, one below 560 points. "5 minutes ago" comes from the words that exist already.
- [x] **Step 5:** what goes wrong (section 7), with **Open another project**.
- [x] **Step 6: Scenes** `page`, `page-dirty`, `page-new` (no commit yet), `page-large`, `page-gone`, `page-narrow`, `page-long` (long names everywhere). Check, lint, build, tests, commit `feat: a page for the open project`.

Done on 2026-12-26. The try with a real pointer in the real window is Task 6.

### Task 4: The line at the bottom

**Files:** create `pkg/app/bottom_line.blood`, `bottom_panel.blood` and their tests; modify `view.blood`, `panels_view.blood` (the height that is left), `gallery.blood`.

- [x] **Step 1: Failing tests** with a pointer at 1080 x 700 and 1360 x 860: the bar is on the page, a task, a pull request, a new task and a filled tool, and not in setup, Settings or without a project; nothing else is under it (the dock, the sidebar, a session's last line and the field for a message end above it); each part opens its panel; the same part, Escape and a press elsewhere close it and the focus goes back; another part changes the panel; a press on a task opens it, also one of a goal's parts; under 900 and under 700 points as designed.
- [x] **Step 2:** `surface_of` takes the bar's 44 points off the height, in one place.
- [x] **Step 3:** draw the bar. Each part is a real button with the words for a screen reader from the design. A station is a ring with its number; red `blood()` for waiting, `bright()` for work, an empty ring for none. Words and signs come from `station_name` and the icons in use. Colour is never the only sign: the waiting ring is filled.
- [x] **Step 4:** the three panels, at most 320 by 360, inside the window also at its smallest size, drawn over the content and below the dialogs. They scroll inside. The panel of files says "Commit them in the Terminal or in your editor." and has no button that changes anything.
- [x] **Step 5:** a number that changes fades over once, and not with Reduce Motion.
- [x] **Step 6:** a measurement: drawing the bar with 500 tasks takes under one millisecond. `line_counts` runs when tasks change, not for each frame.
- [x] **Step 7: Scenes** `line-empty`, `line-busy`, `line-files`, `line-station`, `line-tokens`, `line-narrow`, `line-200`. Check, lint, build, tests, commit `feat: the whole line at the bottom of the window`.

### Task 5: Tools without a task

**Files:** modify `view.blood`, `panels.blood`, `panels_view.blood`, `titlebar.blood`, `workspaces.blood`, `files_state.blood`, `files_view.blood`, `terminal_view.blood`, `diff_view.blood`; tests beside them.

- [x] **Step 1: Failing tests:** on the page only Files and Terminal are there, Browser while the project's app runs, Change after a press on a commit; closed until opened; the page's setting and the task's are kept apart and both survive a restart; an old `workspaces.json` without the new field loads; the button's words are true on the page, in a task, in Settings and with a filled tool; `auto_tool` never picks a tool that is not there; a shell in the project and one in a task both go on while the person changes between them; the place in a file stays, too.
- [x] **Step 2:** a pure function `tools_here(s) -> Vec<Tool>` decides what there is (with a pull request open: Change, Files and Terminal of the project, and nothing of the task that was open before), and every place that lists, opens or moves tools asks it. The kept order of a task's tools is not changed by it.
- [x] **Step 3:** Files shows the project's folder without **Edit**. The refusal in `files_jobs.blood` ("Open a task to change files.") stays as the second lock.
- [x] **Step 4:** Terminal opens in the project's folder with the head "Your project, not a copy".
- [x] **Step 5:** Change shows a commit's patch with its first line, author and time, and none of a task's buttons (no decision, no comment, no "Ask for changes").
- [x] **Step 6:** check, lint, build, tests, commit `feat: files and a terminal for the project itself`.

### Task 6: By hand (the main session)

- [x] Real clicks on the Mac and on Omarchy with a real project; pictures of both side by side. On Omarchy also a whole task from Spec to Merge.
- [x] A very large project (more than 50,000 files): the window stays quick, and the look ends in time. (Omarchy, 2026-12-26: 60,001 files, page filled within 3 seconds, 0.36 s of processor time in 22 s with its Git commands.)
- [x] `git commit` in the person's own terminal while Hades looks: never "index.lock". (Omarchy, 2026-12-26: 792 commits in 40 s beside 6 looks, none failed.)
