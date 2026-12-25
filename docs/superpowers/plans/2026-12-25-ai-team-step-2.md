# AI team, step 2: movement — Implementation Plan

> **For agentic workers:** you get one task from this plan. The "Global Constraints" are those of `docs/superpowers/plans/2026-12-25-ai-team-step-1.md`, word for word, except that movement is now what you build. Read them there first. The design is `docs/superpowers/specs/2026-12-24-hades-ai-team-design.md`, sections 4 and 5. It is binding. Several tasks at once and goals are later steps: do not build them.

**Goal:** A portrait stands where its owner is working, and glides when that changes: on a task's line, in the task list and the project tabs, in Spec, Files and Change, and in Browser.

**Architecture:** One function reads from the log where the teammate at work is. The window keeps that spot beside the session's lines. Every place draws the same small portrait with `stand`, and the UI library moves it.

**Tech Stack:** Blood 0.0.21.

## The contract

In the code already, in `pkg/app/where.blood` and `pkg/app/types.blood`, with tests. Do not change its meaning.

- `State.spot: Option<Spot>` is the teammate at work on the open task: `actor`, `tool`, `path` (a file), `page` (a page of the app), `meets` (numbers of criteria). It is none while the task waits. Never call `spot_of` while drawing.
- `worker_of(task)` is the teammate at work on any task, or none.
- `stand(team, actor, place, task_id, size, v)` draws the portrait of someone who is here now. `v.shared` inside makes it glide from where it last stood in the same `Stand` place. Each person at most once for each place in one frame. Reduce Motion is handled there.
- `portrait(...)` is for a picture that only tells who somebody is.
- A press on a teammate's portrait sends `Msg.Peek { task, who }`. `State.peek` holds the open card. `Msg.ClosePeek` and `Msg.MessageMate` are for Task 3.

## Rules for all three

- Every move comes from the log or from what the person opened. Waiting looks like waiting: no ring, no glow, no portrait at a file. Never play busy.
- A portrait beside text takes its room in the layout. It never lies over words, buttons or the end of a cut name, also at 1080 x 700 and in a dock 360 points wide. A list does not change its row height or jump when a portrait comes or goes.
- Where rows are kept by a revision (`begin_memo_prefixed` and the like), the portrait must be part of the revision, or it stays at its old place. Test it: draw, change the spot, draw again.
- With Reduce Motion the portrait is at its new place at once. After a glide the window draws nothing: test that `Scene.wants_frame()` is false a second later.

---

### Task 1: The line, the list and the tabs

**Files:** `pkg/app/rail.blood`, `pkg/app/head_view.blood`, `pkg/app/tasks_view.blood`, `pkg/app/tabs_view.blood`, `pkg/app/gallery.blood`, `pkg/app/click_tests.blood`; their `_tests`.

- [ ] **The line.** At the station where the task is, a portrait of 24 points stands on the track in the place of the red dot: whoever's move it is. That is the person when `needs_person(t)`, else `t.owner_of(t.station)`. At Test, and when the task is finished, the dot stays as it is today. Use `stand(…, .Line, …)`, centred on the station's point of the track; the track gets the height it needs.
- [ ] While somebody works, the turning arc of today goes round the portrait. While the task waits for the person, a still ring in `bright()`. While it waits in the queue or is paused, no ring, and the portrait at 0.45 opacity.
- [ ] Under the stations stay the names, without portraits: a face is at one place only. The button of who builds keeps working and keeps its spoken name.
- [ ] When a task goes back from Review to Build, the portrait of the builder glides in from where it stood; when another person takes the next station, theirs appears there while the old one goes. Do not make one person's face travel with another's name.
- [ ] **The list.** The row of a task shows at its right end `stand(…, .List, …)` at 20 points for `worker_of(task)`. A waiting task shows `portrait` at 0.45 opacity of whoever holds it, and nothing when it waits for the person: the words say that already. The open task also shows the person's own portrait, `stand` with `hades.core.person("")`, left of the other: choose another task and it glides there. The row keeps its height.
- [ ] A press on a portrait in the list opens the card, a press beside it opens the task, as today. Prove both with a real pointer.
- [ ] **The tabs.** A project tab shows `stand(…, .Tab, …)` at 16 points for the first of its tasks with a `worker_of`. The red dot for "needs you" stays and goes before it. The tab's title is cut earlier so that nothing overlaps, and its spoken name says ", Ines is working". The tab stays one button.
- [ ] Gallery scenes `move-line`, `move-list` (two projects, one at work, one waiting), `move-back` (Build after a rejection). Draw them with `scripts/shots.sh` at both sizes and look at them.
- [ ] Commit: `feat: a portrait stands on the line, in the list and on the tab where its owner works`

### Task 2: Spec, Files, Change and Browser

**Files:** `pkg/app/spec_view.blood`, `pkg/app/files_view.blood`, `pkg/app/change_view.blood`, the file that draws Change's file heads, `pkg/app/preview_view.blood`, `pkg/app/browser_view.blood` only if the bar needs it, a new `pkg/app/gallery_moves.blood`, `pkg/app/gallery.blood` (one line to reach it), `pkg/app/click_tests.blood`; their `_tests`.

- [ ] **Spec.** The first card of `spot.meets` shows `stand(…, .Criterion, …)` at 20 points at the right of its pills. The other cards that the same file is for have a quiet line in the card's border colour of "at work" as they have today; no second portrait. The card stays one button apart from the portrait.
- [ ] **Files.** The row of `spot.path` shows `stand(…, .File, …)` at 18 points at its right end. When the file is inside folded folders, the portrait stands on the deepest folder that is on screen in the list, so it is always somewhere true. The search's result rows show it too. The file the person has open shows the person's portrait in the same way; on the same row the person's comes first.
- [ ] **Change.** The head of the file of `spot.path` shows `stand(…, .Change, …)` at 18 points, before the counts. If the list of files at the top shows the same file, only the head of the file has it.
- [ ] **Browser.** While `spot.page` is not empty, the bar with Run and Point has at its right end `stand(…, .Page, …)` at 22 points with the words `doing_words(spot)`, such as "Looking at /about", cut to the room there is. The page is a native view above the window, so nothing is drawn over the page itself. When the bar is not shown, neither is the portrait.
- [ ] A path or page is an agent's text: shown on one line and cut. A path outside the project simply matches no row.
- [ ] Files lists of 20,000 rows stay as fast as today: find the row once when the spot or the rows change, not once for each row while drawing. The speed tests that exist must pass unchanged.
- [ ] Gallery scenes `move-spec`, `move-files`, `move-folded`, `move-change`, `move-page`. Draw them at both sizes and with a narrow dock, and look at them.
- [ ] Commit: `feat: a portrait stands at the criterion, the file and the page its owner works on`

### Task 3: The card about a teammate

**Files:** new `pkg/app/peek_view.blood`, `pkg/app/update.blood`, `pkg/app/view.blood`, `pkg/app/main.blood` (focus only), `pkg/app/session_view.blood` and `pkg/app/step_view.blood` (portraits there become pressable), a new `pkg/app/gallery_peek.blood`, `pkg/app/gallery.blood` (one line to reach it), `pkg/app/click_tests.blood`; their `_tests`, new `peek_view_tests.blood`.

- [ ] `Msg.Peek` opens the card, `Msg.ClosePeek`, Escape and a press beside it close it. A second press on the same portrait closes it too. It closes by itself when another task is opened or another screen shown.
- [ ] The card lies over the window like the menu of a tool's tab does (`panels_menu.blood`): one card, 300 points wide, in the middle column under the line of the task, always whole on screen. While it is open the page in Browser must not cover it: do what the dialogs do about that.
- [ ] It shows `portrait` at 44 points, the name, the job in words, then what the teammate is doing: `doing_words(State.spot)` when it works on the open task; "Working at Build" and the like when it works on another task; "Waiting in the queue", "Waiting for you" or "Not at work" otherwise. Below that the title of the task on one line. All of it follows the news while the card is open.
- [ ] Two buttons: **Message Ines** and **Close**. The first opens the task if it is not open, closes the card and puts the caret into the message box; text half typed there stays. If unsaved work holds back opening another task, as it does in the list, the same question comes. When the task takes no messages, because it is finished, the button is not there.
- [ ] The portraits beside messages in the session open the card as well. They do not glide: use `portrait` with a button over it as in `stand`, and share that code instead of writing it twice.
- [ ] A press on a teammate who is not in the team any more, or a task that is gone, shows nothing and leaves no card behind.
- [ ] Tests with a real pointer: open from a session portrait, press beside it, Escape, Message. A test that the caret is asked for the right field.
- [ ] Gallery scenes `peek`, `peek-other`, `peek-waiting`. Draw them at both sizes and look at them.
- [ ] Commit: `feat: a press on a teammate shows what it is doing and takes a message to it`

---

### After the three (the orchestrator)

- [ ] Merge, look at all scenes, and run a whole task in a real window with the stand-in model. Match each move on screen to an entry of the log.
- [ ] Measure the processor time of a window that stands still: at most 5% of a core.
