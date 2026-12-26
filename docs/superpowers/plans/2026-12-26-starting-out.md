# Starting out Implementation Plan

> **For agentic workers:** you get one task from this plan. Read "Global Constraints", "What was tried by hand", "How it hangs together" and your own task. The design is `docs/superpowers/specs/2026-12-26-starting-out-design.md` and is binding. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A person with an empty computer gets from the first window to a running task without leaving Hades, and can go through the first start again as often as they like.

**Architecture:** Plain rules (names, addresses, what is left out) live in `pkg/core/start.blood`. `pkg/engine` makes, looks at and copies projects with Git. One new thread in the app, the starts thread, runs that work, so neither the window nor the desk waits for it. A layer around the key storage gives a test folder keys of its own.

**Tech Stack:** Blood 0.0.21, `/usr/bin/git`.

## Global Constraints

- "Global Constraints" and "Lessons about Blood" of `2026-12-25-ai-team-step-1.md` hold here too, except the report's place: `/tmp/hades-release/NAME.report.md`.
- `pkg/app/types.blood`, `update.blood`, `main.blood` and `desk.blood` are near or over the size limit. New state, messages and drawing go into the new files named below, joined by one variant or one field, the way `Browser(BrowserMsg)` and `BrowserState` are.
- All Git runs through `hades.engine.git_raw` and its neighbours, so hooks stay off. Every `git init` and `git clone` gets `--template=`, because a template folder can hold hooks.
- Hades never deletes, moves or changes a file it did not make. What it made and has to take away again it names itself, one path at a time.
- No Mac words in lines that hold for every system.
- The person's words, exactly: **Create a project**, **Open a folder**, **Copy one from the internet**, **Start Git here**, **Show the files**, **Choose another folder**, **Set up again**, **Start fresh**, **Remove test keys**. Setup's heading: "What are you working on?".
- Tests use a temporary folder with its own `HOME`, so the settings of the person's Git never take part.

## What was tried by hand, 2026-12-26

- **Git itself can list what a first commit would hold, without touching the folder.** With a repository somewhere else, `git init --bare --template= TMP/look.git`, then `git --git-dir=TMP/look.git --work-tree=FOLDER -c core.bare=false -c core.excludesFile=TMP/left-out ls-files --others --exclude-standard -z`. It follows the folder's own `.gitignore` and our list, and changes nothing in the folder. A folder that is a repository of its own comes as one entry that ends in `/`.
- **The commit can hold exactly what the person saw:** the same names, each followed by a zero byte, go to `git --literal-pathspecs add --pathspec-from-file=- --pathspec-file-nul` through standard input. Names with spaces, letters such as `ä`, and `[` work.
- Keys: `ui.desktop.CredentialHost` is a service, and `OnePass` in `pkg/app/services.blood` shows how a layer wraps the service of the same name. All key names in Hades and Charon pass through that service.
- `/usr/bin/git` on a Mac without Apple's developer tools is only a stub that opens Apple's installer window. `/usr/bin/xcode-select -p` ends with 0 when real tools are there and opens nothing.
- **What Git says when a copy goes wrong** (Git of Apple's tools, `LC_ALL=C`, exit code 128 each time). Every ssh failure ends with the same four lines, "fatal: Could not read from remote repository. / Please make sure you have the correct access rights / and the repository exists.", so the last line is useless there; the line before it counts:
  - private or not there, over https: `fatal: could not read Username for 'https://github.com': terminal prompts disabled`. GitHub answers the same for both. With a saved sign-in: `remote: Repository not found.` or `fatal: Authentication failed for '…'`.
  - not there on other servers: `fatal: repository 'https://example.com/a/b.git/' not found`
  - no such host: `Could not resolve host: NAME`; over ssh `ssh: Could not resolve hostname NAME: …`
  - nobody answers: `Failed to connect to HOST port N after N ms: …`
  - ssh does not know the host: `Host key verification failed.`
  - ssh is not let in: `git@github.com: Permission denied (publickey).`
- An empty project copies with exit code 0 and "warning: You appear to have cloned an empty repository."; then `rev-parse --verify HEAD` fails.

## How it hangs together

```blood
// pkg/app/starting.blood: what the window knows and says
pub enum StartForm { Closed, Menu, Create, Copy, Folder }
@derive(Eq, Show)
pub struct Starting {
    pub form: StartForm = .Closed
    pub name: str = ""
    pub place: str = ""
    /// The person changed the place, so it no longer follows the name.
    pub place_typed: bool = false
    pub address: str = ""
    pub found: Option<hades.engine.FolderLook> = .None
    /// Files on the list of secrets that the person ticked.
    pub ticked: Vec<str> = []
    pub show_files: bool = false
    /// What is going on, "Copying, 45 %", or empty.
    pub busy: str = ""
    pub problem: str = ""
    /// The picker was opened for the place of a new project and not to open one.
    pub picking_place: bool = false
}
@derive(Eq, Show)
pub enum StartMsg { Open { form: StartForm }, Close, Name { text: str }, Place { text: str }, PickPlace, Address { text: str }, Create, OpenInstead, Copy, StartGit, Tick { path: str }, ShowFiles, Cancel }

// pkg/app/starting_work.blood: the starts thread
@derive(Eq, Show)
pub enum StartJob {
    Create { name: str, place: str }
    Look { folder: str }
    StartGit { folder: str, files: Vec<str>, write_ignore: bool }
    Copy { address: str, place: str }
}
@derive(Eq, Show)
pub enum StartNews { Busy { text: str }, Looked { look: hades.engine.FolderLook }, Done { repo: str, branch: str }, Failed { why: str } }
```

`State.starting: Starting`, `Msg.Start(StartMsg)`, `Command.Start(StartJob)`, `Command.StopStart`, `News.Start(StartNews)`, `Wires.starts: Channel<StartJob>`, `Wires.start_stop: Channel<bool>`. `Wires.send` takes both commands past the desk, as it does `Ask` and `Wish`. After `Done` the window sends `.OpenProject { path }`, so the desk stays the only one that keeps the list of projects.

---

### Task 1: Keys of a test folder

**Files:** create `pkg/app/key_shelf.blood`, `key_shelf_tests.blood`; change `pkg/app/main.blood`, `titlebar.blood`, `about_view.blood`, `config.blood` (one new function), `types.blood`, `gallery.blood`.

**Produces:**

```blood
/// The ending of every name in the key storage: empty for the folder Hades always uses, " test 3f9a1c2b7d10"
/// for any other. `dir` and `usual` are real paths.
pub fn shelf_tail(dir: str, usual: str) -> str needs { charon.crypto.System }
/// The key storage with that ending on every service name.
pub layer TailedKeys(tail: str): ui.desktop.CredentialHost needs { ui.desktop.CredentialHost }
/// Every entry Hades may have made: (service, account).
pub fn entries_of(c: Config, servers: Vec<str>) -> Vec<(str, str)>
/// Deletes them one after the other. Stops at the first that cannot be deleted and names it.
pub fn remove_entries(entries: Vec<(str, str)>) -> Option<str> needs { ui.desktop.CredentialHost }
```

- [x] Tests first: the usual folder gives an empty ending, also with a slash at the end and through a link; another folder gives 12 hexadecimal digits from the SHA-256 of its real path; two folders differ; the names that reach the storage are, letter for letter, `hades` and `Hades sign-in` for the usual folder and `hades test 3f9a…` for another; a name missing under the ending is `NotFound` although the real one is there.
- [x] `main` makes the data folder first, resolves it and the usual one, and provides `TailedKeys` around everything after it. It is always provided, with an empty ending for the usual folder, so that there is one way and not two. When `HOME` is missing the folder counts as a test folder.
- [x] `entries_of` holds: every provider in the settings, `chatgpt`, `chatgpt-host`, `chatgpt-known`, `update-link` and `github account` under `hades`; every known server under `Hades sign-in`. A comment at each place that makes a new account name says to add it here, and a test compares the list with the constants.
- [x] `State.test_folder: bool`. While it is on, the top bar shows "Test folder" as quiet text at the right of the tabs, with the folder's path as its description for screen readers. It gives way before the tabs do when there is no room.
- [x] About shows, only in a test folder, **Remove test keys** and "Keys made in this window are stored apart from your real ones." Afterwards: "The test keys are gone.", or which one could not be removed.
- [x] Closing the window of a test folder that holds keys asks once: "Remove the test keys?" with **Remove and quit**, **Keep and quit**, **Cancel**. The question about unsaved files comes before it.
- [x] Gallery scenes `test-folder`, `test-folder-quit`. Commit `feat: a test folder has keys of its own`.

**Reviewer, by hand:** with a new folder no model and nobody signed in although the real entries exist; a pasted key appears in the key storage under the test name only; the real app still knows its models.

### Task 2: Names, addresses and what is left out

**Files:** create `pkg/core/start.blood`, `start_tests.blood`.

**Produces:**

```blood
/// "Tide shop" gives "tide-shop". Empty when nothing usable is left.
pub fn project_folder(name: str) -> str
/// What the person typed as an address, checked. `github` is "owner/name" for a project at github.com, or empty.
@derive(Eq, Show)
pub struct CopyFrom { pub url: str, pub folder: str, pub host: str, pub github: str }
pub fn read_address(text: str) -> std.Result<CopyFrom, str>
/// The owner and name in any address of a project at github.com, or `None`. Part 2 uses it for `origin`.
pub fn github_name(url: str) -> Option<str>
/// Lines for a new `.gitignore`, and the ones among them that name secrets.
pub const LEFT_OUT: [str; 17]
pub const SECRET_FILES: [str; 7]
pub fn is_secret_file(path: str) -> bool
```

- [x] `LEFT_OUT`, in this order: `node_modules/`, `.venv/`, `target/`, `build/`, `dist/`, `.env`, `.env.*`, `!.env.example`, `*.pem`, `*.key`, `id_rsa*`, `id_ed25519*`, `.DS_Store`, and the comment lines `# Installed and built`, `# Secrets`, `# System` with one empty last line. `SECRET_FILES` is `.env`, `.env.*`, `*.pem`, `*.key`, `id_rsa*`, `id_ed25519*`, `!.env.example`.
- [x] `project_folder`: small letters, digits and single dashes, none at the ends, at most 64. Letters with marks lose the mark ("Café Zürich" gives `cafe-zurich`); look in `std.text` for a way before writing a table. Emoji and other scripts fall away; a name of only those gives nothing. `..`, `con` and a name with slashes are harmless afterwards; test it.
- [x] `read_address` takes `https://HOST/PATH`, `ssh://…`, `git@HOST:PATH`, `github.com/owner/name` and `owner/name`. It refuses, each with its own sentence that says what to type instead: a user name with a password or any `user@` in `https`, `http://`, `file://`, `ext::` and every other `::` form, a leading dash, spaces, control characters, more than 2,000 bytes, and a path without a name. `folder` is the last part without `.git`, passed through `project_folder`. A page inside a project, such as `github.com/owner/name/tree/main`, gives the project.
- [x] `github_name("git@github.com:You/tide-shop.git")` is `You/tide-shop`; `github.com.evil.example` and `evil.example/github.com/a/b` are `None`.
- [x] Commit `feat: rules for names and addresses of projects`.

### Task 3: Create a project, and the three choices

**Files:** create `pkg/engine/new_project.blood`, `new_project_tests.blood`, `pkg/app/starting.blood`, `starting_view.blood`, `starting_work.blood` and their tests; change `launch_view.blood`, `setup.blood`, `titlebar.blood`, `desktop.blood`, `new_task_view.blood` (hint), `types.blood`, `update.blood`, `desk.blood` (`Wires`), `main.blood`, `gallery.blood`, `click_tests.blood`.

**Uses:** Task 2.

**Produces:**

```blood
/// Why a project could not be started, in words for the person.
pub enum StartError { Refused { why: str } }
pub enum GitThere { Yes, No, OffersInstall }
pub fn git_there() -> GitThere needs { std.sys.Process, std.sys.Clock }
/// Makes `place` with README.md, .gitignore, Git on `main` and a first commit. Returns its real path.
pub fn make_project(place: str, name: str) -> str needs { std.sys.Process, std.sys.Clock, std.sys.Env, std.sys.Fs } fails { StartError }
pub fn run_starts(dir: str, w: Wires) needs { std.sys.Process, std.sys.Clock, std.sys.Env, std.sys.Fs }
```

- [x] Tests first for `make_project` with real Git: a new folder; missing parents are made; an existing empty folder; a folder with one hidden file is refused with the design's words; a file at that place; a place inside another project is refused with its name; the first commit is "Start NAME" on `main`, holds the two files, and has the person's Git name or Hades'; `README.md` is `# NAME` and one empty line.
- [x] After each step that can fail (folder, two files, init, add, commit) the test makes that step fail once: everything made is gone, an empty folder that was there before is still there, and the parents that were made stay when something else has appeared in them.
- [x] `git_there` is asked before **Create project**, **Start Git here** and **Copy**. On the Mac: "Hades needs Git. macOS can install it for you." with **Install Git**, which runs `/usr/bin/xcode-select --install`, and **Try again**. On Linux: "Hades needs Git. Install the package git with your system's package manager, then try again."
- [x] The starts thread does one job at a time. While it does, `start_stop` ends the running program through the callback of `run_streaming`, and closing Hades does the same. It ends when `starts` closes; `main` closes and joins it with the others.
- [x] The last setup step: heading "What are you working on?", the sentence from the drawing, three wide buttons with a title and a quiet line each ("Start something new in an empty folder", "Something you already have on this computer", "Paste its address, such as github.com/you/shop"), **Skip for now**. Up and Down move between them, Enter presses.
- [x] The **+** opens a menu below itself with the same three words. Escape, a press beside it and a choice close it. Its name for screen readers is "Add a project". The forms for Create and Copy stand in the middle, in setup as well as later, with **Back**.
- [x] **Create a project:** Name has the caret. Where follows it, shown with `~` for the home folder, and starts at the folder used last, at first `~/Projects`; the parent is kept in the settings as `projects_folder: str = ""`. **Choose another place** picks the parent with the folder picker; the answer goes to the form and not to `accept_folder`. An existing folder with files shows the refusal with **Open it instead**.
- [x] Afterwards the new project is on show with the New task form, and its hint is "For example: a page that shows today's tides" while the project has no tasks.
- [x] Gallery: `start-setup`, `start-menu`, `start-create`, `start-create-busy`, `start-create-exists`, `start-no-git`. Click tests with a real pointer for each button at both sizes. Commit `feat: start a new project in Hades`.

### Task 4: A folder without Git

**Files:** create `pkg/engine/look_folder.blood`, `look_folder_tests.blood`; change `new_project.blood`, `starting*.blood`, `desk.blood` (`open_project`), `new_task_view.blood`, `gallery.blood`, `click_tests.blood`.

**Produces:**

```blood
@derive(Eq, Show)
pub struct SeenFile { pub path: str, pub size: u64, pub secret: bool }
/// What the first commit of a folder would hold, largest first. `inner` are folders with a Git of their own.
@derive(Eq, Show)
pub struct FolderLook { pub folder: str, pub files: Vec<SeenFile>, pub total: u64, pub inner: Vec<str>, pub has_ignore: bool, pub has_git: bool, pub left_out: Vec<str> }
pub const LOOK_LIMIT_NS: u64 = 20_000_000_000
pub const MANY_FILES: u64 = 20_000
pub const LARGE_FILE: u64 = 50 * 1024 * 1024
pub fn look_at_folder(folder: str, scratch: str, keep_going: () -> bool) -> FolderLook needs { … } fails { StartError }
/// Starts Git and commits exactly `files`. A folder whose Git has no commit yet keeps its Git.
pub fn start_git(folder: str, files: Vec<str>, write_ignore: bool, name: str) -> str needs { … } fails { StartError }
```

- [x] `look_at_folder` works as under "What was tried by hand", with the scratch repository in the data folder and removed at the end. Without a `.gitignore` the list of Task 2 leaves files out; `left_out` names those of its lines that matched something at the top of the folder. With one, nothing but the folder's own rules leave files out, and `is_secret_file` marks the rest.
- [x] Refused before counting: the home folder, `/`, a folder that is not a folder, a folder inside another project. After 20 seconds: "This folder is very large. Choose a smaller one."
- [x] `start_git` commits by the list through standard input as tried. A file that has gone since is refused with its name, before the commit. After a failure the `.git` and `.gitignore` that Hades made are gone; one that was there before is untouched. Nested repositories are never entered.
- [x] `open_project` tells "no Git" and "no commit" apart from every other refusal, and the window then sends `Look` instead of showing the sentence, from the picker, from the typed path, from **Open it instead** and from **Choose folder** in New task. All other refusals stay as they are, with their tests.
- [x] The form: "Start Git in NAME?", the sentence from the drawing, "First commit 418 files, 12 MB", "Left out node_modules, .env", folders with a Git of their own as "Not included, because it has its own Git: inner". Secret files in red with a tick each, off, under "These usually hold passwords." More than 20,000 files or one over 50 MB is said, and **Start Git here** needs a tick "I want all of them" then.
- [x] **Show the files** opens a list that scrolls and draws only the rows on show; test it with 20,000.
- [x] Gallery: `start-folder`, `start-folder-secrets`, `start-folder-files`, `start-folder-large`. Commit `feat: open a folder that does not use Git yet`.

Merged 2026-12-26 with corrections from the review: the first commit uses an index of its own, so nothing that was staged before slips in. Tried with a real pointer on the Mac the same day: the folder window, the list, the secret's tick, the commit and a restart are right.

Left from that try, to do after Task 5: cancelling the folder window after **Choose another folder** must bring the form back (`.ChooseFolder` closes it first); a step that was skipped must not show the tick of a finished one.

### Task 5: Copy one from the internet

**Files:** create `pkg/engine/copy_project.blood`, `copy_project_tests.blood`; change `starting*.blood`, `git.blood` only if a parameter is missing, `gallery.blood`, `click_tests.blood`.

**Produces:**

```blood
pub enum CopyEnd { Copied { repo: str, submodules: bool }, Empty { repo: str }, Stopped }
/// Copies into a folder of its own beside `place`, then renames it. `extra` is for tests and for the token of part 2.
pub fn copy_project(from: hades.core.CopyFrom, place: str, extra: Vec<str>, on_progress: str -> (), keep_going: () -> bool) -> CopyEnd needs { … } fails { StartError }
```

- [x] The command: `git -c protocol.ext.allow=never -c protocol.file.allow=never clone --progress --no-recurse-submodules --template= -- URL PLACE.hades-copy-NUMBER`, at most 30 minutes. Tests copy from a repository on the same computer by allowing `file` through `extra`.
- [x] Environment as in `git_raw`, and besides `SSH_AUTH_SOCK` when it is set and `GIT_SSH_COMMAND=/usr/bin/ssh -o BatchMode=yes`, so that `ssh` never asks where nobody sees it.
- [x] Progress is read from "Receiving objects: 45%" and "Updating files: 45%", split at carriage returns too, and shown at most four times a second: "Copying, 45 %".
- [x] What went wrong becomes one of these, never Git's raw text: not let in (the design's sentence); no such host or no connection; "This computer has never connected to HOST. Run ssh HOST once in a terminal, then try again."; not a project; disk full; the place is taken. Everything else: "Copying did not work." with Git's last line, made one safe line, without the address.
- [x] After a stop or a failure the folder of its own is gone. Only that folder is removed, and only when this run made it. A left one from a crash is named in the next refusal and not removed.
- [x] With submodules: "NAME uses parts from other projects. They were not copied." An empty project goes on with the form of Task 4.
- [x] Gallery: `start-copy`, `start-copy-busy`, `start-copy-refused`. Commit `feat: copy a project from the internet`.

Done on 2026-12-26. Copied for real by the main session through `copy_project`, without any saved sign-in: a small and a larger public project, one that is not there, and a server that does not exist. Each said the right sentence and left nothing behind. With real clicks on the Mac: a wrong address, **Stop** at 49 % of a large project (no folder and no Git left), a real copy up to **New task**, and a cancelled folder window, after which the form is still there and the keyboard works. Not tried yet: over ssh, a private project, and the form on Omarchy.

### Task 6: Set up again, and Start fresh

**Files:** create `pkg/app/start_over.blood`, `start_over_view.blood`, `fresh.blood` and their tests; change `settings_view.blood`, `setup.blood`, `launch_view.blood`, `services.blood`, `types.blood`, `main.blood`, `gallery.blood`, `click_tests.blood`.

**Uses:** `entries_of` and `remove_entries` of Task 1, `chatgpt_sign_out`.

**Produces:**

```blood
/// `None` while setup is not being gone through again.
pub again: Option<Step>        // in State
/// Written when the person chose Start fresh, carried out at the next start before anything is opened.
@derive(Eq, Show, std.Json)
pub struct Fresh { pub tasks: bool, pub into: str = "" }
pub fn carry_out_fresh(dir: str) needs { … } fails { std.sys.IoError }
```

- [x] **Set up again** shows the steps setup has now (signing in only where accounts can be used, A model, A project) with what is saved. It never asks for a name; that question went away on 2026-12-26. **Continue** goes on and saves only what changed; **Leave** goes back to Settings from every step. A connected model shows as connected with **Continue**. No agent is stopped and no `skip_…` value changes. A test has a task at work the whole time.
- [x] **Start fresh** is a page of its own: what goes, what stays, tasks whose work is not merged by name, **Keep the tasks** (marked) and **Delete them too**, the red button **Start fresh**, **Cancel**. While an agent works the button is off with "An agent is working. Stop it first, or wait."
- [x] The order: end the sign-ins at OpenAI, at the account server and at GitHub the way their own buttons do, and wait for each, because a thread that still holds a sign-in could write it into the key storage again; remove the entries; write `fresh.json`; close everything; carry it out; open again. When an entry cannot be removed, its name in plain words is shown and nothing after it happens. An unanswered sign-out does not stop it and is said afterwards.
- [x] `run_app` returns whether to begin again, and `main` calls it in a loop: the same program, a new window, no second process.
- [x] `carry_out_fresh` runs before `open_home` gives the folder to anybody: it renames `settings.json` and `workspaces.json` to `before-fresh/`, and with `tasks` also `hades.db` with its two neighbours, after it has removed each task's worktree with `Workspace.remove`. Branches named `hades/…` stay in the projects, and the page says so. Every fresh start puts things aside in a folder of its own (`before-fresh`, `before-fresh-2`, …), named in `fresh.json`; nothing put aside is ever deleted. An error on the way puts `fresh.json` aside and is told in the window, so it never keeps Hades from opening and never runs again by itself. `fresh.json` goes last, so a crash in between carries on.
- [x] After **Keep the tasks** the projects come back from the tasks, as `find_places` already does; setup still asks for the project.
- [x] Gallery: `again-model`, `again-project`, `fresh`, `fresh-working`, `fresh-failed`. Commit `feat: go through the first start again`.

**Reviewer, by hand,** on the Mac and on Omarchy, in a test folder: the whole first start from nothing with each of the three choices up to a running task; **Set up again** while an agent works; **Start fresh** both ways. Then the person does it once.

---

## Order and who may work at the same time

Task 1 and Task 2 share no file and can run at once. 3, 4, 5 and 6 follow one after the other, because they share the forms. Part 2's Tasks 1 and 3 can run beside any of these.

## Where the design is met

| Design | Tasks |
|---|---|
| 2 Create a project | 2, 3 |
| 3 Open a folder | 2, 4 |
| 4 Copy one from the internet | 2, 5 |
| 5 Keys of a test folder | 1 |
| 6 Set up again, Start fresh | 6 |
| 8 Tests | in each task; by hand after 1 and 6 |
- [x] By hand with a pointer on the Mac (2026-12-26, test folder): **Set up again** to the end and left with Escape; **Start fresh** keeping the tasks, deleting them, and without any task. Real key names, the project and its branches unchanged; three folders put aside. Not tried: ending a real ChatGPT, account or GitHub sign-in.
