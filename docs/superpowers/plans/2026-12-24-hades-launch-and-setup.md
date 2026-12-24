# Launch and Setup Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans. Steps use checkboxes for tracking.

**Goal:** Hades opens with a splash, walks a new person through setup, comes back where they left off, and shows a window when it cannot start.

**Architecture:** What a person must still do is a pure function of what is saved. The window thread draws the splash and the steps. The desk thread saves. The line thread checks the model, because that can take long. A window without threads explains a failed start.

**Tech Stack:** Blood 0.0.21 with `ui`, `ui.app`, `ui.desktop`; `hades.engine`; `hades.core`.

**Spec:** `docs/superpowers/specs/2026-12-24-hades-panels-design.md`, sections 2, 3, 8, 9 and 10.

## Global constraints

- A key goes from the clipboard to the Keychain. The window, the log and the settings file never hold it.
- Existing `settings.json` files and existing tasks still load.
- Nothing in `hades.core` or the event log changes.
- A broken file is never deleted. `workspaces.json` may be moved aside; `settings.json` is left alone.
- Files stay under 400 lines and functions under 50. Text on screen is plain English.
- Colours come only from `look.blood`: black `#000000`, chosen `#242424`, line `#2B2B2B`, grey `#9A9A9A`, white `#F2F2F2`, blood red `#DC2626`, bright red `#FF4A43`.

## Decisions made while planning

- `workspaces.json` starts now, with only a repository and its last task. Plan 3 adds layouts to it.
- The model is saved only after the test request succeeds. So "a model is saved" always means "it worked once", and setup needs no flag for it.
- The new colours arrive now for the whole window, because every colour is in one file. A black setup that leads into a blue window would look broken. The new layout stays in part 3.
- The name and colour can be changed later in Settings.

### Task 1: What is saved

**Files:** `types.blood`, `config.blood`, `workspaces.blood` (new), `config_tests.blood`, `workspaces_tests.blood` (new)

**Produces:**
- `Config` + `name: str = ""`, `color: u64 = 0`, `skip_model: bool = false`, `skip_project: bool = false`
- `Workspace { repo: str, branch: str = "main", task: str = "" }`, `Workspaces { open: str = "", list: Vec<Workspace> = [] }`
- `Workspaces.visit(ws, repo, branch, task) -> Workspaces`, `Workspaces.now(ws) -> Option<Workspace>`
- `load_workspaces(dir) -> (Workspaces, str)`: the second part says what was moved aside, or is empty
- `save_workspaces(dir, ws)`, `has_model(c, keys) -> bool`, `with_model(c, provider, model, keys) -> Config`

- [x] Tests: an old settings file loads and has no name; names of 0, 1, 40 and 41 characters, and with a control character; a visit adds once, opens, and keeps the last task; a broken workspaces file is moved aside; `with_model` leaves roles that already work alone
- [x] Code, then `blood test pkg/app`

### Task 2: Which step comes next, and the splash's end

**Files:** `setup.blood` (new), `setup_tests.blood` (new), `types.blood`, `update.blood`

**Produces:** `Step { You, Model, Project }`, `next_step(s) -> Option<Step>`, `State.go_on(mut s)`, `State.leave_splash(mut s) -> Vec<Command>`, `State.setup(mut s, msg) -> Vec<Command>`

- [x] Tests: a new install gets You, Model, Project in order; half-done setup starts at the right step; a skipped step is not asked again but can be opened; the splash waits for both the loading and 0.8 s; a relaunch opens the last task; a failed check stays on the step and keeps what was typed
- [x] Code, then tests

### Task 3: The threads

**Files:** `desk.blood`, `line.blood`, `threads_tests.blood`

**Produces:** `Command.SetYou`, `.SkipStep`, `.ConnectModel { provider, model, with_key }`, `.KeepModel { provider, model }`, `.OpenProject { path }`; `Job.Connect { provider, model }`; `News.Places { places }`, `.Ready`

- [x] Tests with real threads, a real repository and the memory Keychain: the name is saved; a folder without Git and one without commits are refused in words; a good folder is saved with its branch; a model that cannot be reached is not saved and its key is deleted; tasks from before get a workspace
- [x] Code, then tests

### Task 4: What the person sees

**Files:** `launch_view.blood` (new), `launch_view_tests.blood` (new), `look.blood`, `rail.blood`, `view.blood`, `welcome_view.blood`, `settings_view.blood`, `new_task_view.blood`, `gallery.blood`

- [x] Tests: each step's fields and buttons send the right message; Continue does nothing without a name; the stopped window shows the reason and offers the file only if there is one
- [x] Code, then pictures of every screen at 1360 x 860 and 1080 x 700, and look at them

### Task 5: Starting and failing to start

**Files:** `main.blood`

- [x] The window opens on the splash. A second copy, a broken settings file, and a log that cannot be opened each show a window with the reason, **Quit**, and **Show the file** if a file is the cause
- [x] The folder picker opens from the window thread
- [x] Run the real program on throwaway folders for each case and photograph its window

### Task 6: Finish

- [x] All tests without the cache, lint, one independent review, documents, commit

## What the review changed

One independent review found nine faults. All are fixed, and all but the wording of one message have a test.

- A pasted key could replace a good saved key and then fail its check. It now gets its own provider name.
- A key left over from a try that never ended is deleted before that provider name is used again.
- A check ends after 60 seconds, or when the threads end.
- Choosing the kind of model that is already chosen keeps what was typed.
- After an upgrade, each project remembers its newest task, not its oldest.
- A second broken `workspaces.json` no longer overwrites the first one set aside, and a file that cannot be read is never written over.
- A folder inside a project is refused by name, instead of opening the whole project unasked.

## Not verified

- Clicking through setup in the real window, the folder picker included. That needs the macOS Accessibility permission.
- A real model, which is part 2. Tests use a scripted one.
- Test coverage was not measured.
- Setup pictures at 1080 x 700. The gallery draws only 1360 x 860, so a layout test covers the tallest step.
