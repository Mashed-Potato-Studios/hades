# AI team, steps 3 and 4: side by side, and goals — Implementation Plan

> **For agentic workers:** you get one task from this plan. The "Global Constraints" are those of `docs/superpowers/plans/2026-12-25-ai-team-step-1.md`, word for word, except that several tasks at once and goals are now what you build. Read them there first. The design is `docs/superpowers/specs/2026-12-24-hades-ai-team-design.md`, sections 2, 3 and 7. It is binding.

**Goal:** Up to five tasks run side by side, each teammate on one at a time, under one daily token limit. A goal becomes a list of parts that the lead approves, and the parts become tasks by themselves.

**Architecture:** The rules are pure functions in `hades.core`. Several line threads share one `Floor` behind a lock. The desk thread alone starts the parts of a goal, so no part can start twice.

**Tech Stack:** Blood 0.0.21.

**Order:** Tasks 1 and 2 first, side by side. Then Tasks 3 and 4, side by side, from the merged result.

## The contract

In the code already, with tests. Do not change its meaning.

- `pkg/core/floor.blood`: `Floor` with `ask`, `next`, `take`, `give_back`, `leave`; `Claim`, `claim_of(task)`, `MAX_AT_ONCE`, `waits_behind(task, tasks)`.
- `pkg/core/goal.blood`: `GoalCreated`, `PartsSubmitted`, `PartCreated`; `Task.is_goal`, `parts`, `part_of`, `brief`; `part_id`, `part_stands`, `due_parts`, `without_part`, `MAX_PARTS`. An approved goal has status `Merged`, and `due_parts` answers only then.
- `Task.spent` counts every token a task ever used. `Task.tokens` starts over when it is resumed.
- `pkg/app/types.blood`: `Config.at_once` and `day_tokens`; `Command.CreateGoal`, `SubmitParts`, `ApproveSpecs`; `SeenSpec`; `News.Day`; `State.day_used`; `TaskDraft.is_goal`; `Msg.DraftIsGoal`, `SetPartBuilder`, `DropPart`, `ApproveSpecs`, `DraftAtOnce`, `DraftDayTokens`.

---

### Task 1: Side by side, with a daily limit

**Files:** `pkg/engine/session.blood`, `pkg/engine/flow.blood`, `pkg/engine/store.blood`, new `pkg/engine/day.blood`, `pkg/app/line.blood`, new `pkg/app/shift.blood`, `pkg/app/main.blood`, `pkg/app/desk.blood` (only what this task names), `pkg/app/config.blood` (`engine_settings` only); their `_tests`.

- [ ] **The shared floor.** `shift.blood` holds one `Floor` behind a lock, made and shared the way `PassLock` is. A lock is held only for the pure step, never during work, git, a request or a wait.
- [ ] **The threads.** `main.blood` starts `MAX_AT_ONCE` line threads that work on tasks, and one more that does only `Clean` and `Check`, so these never wait for a place. `Drive` asks the floor; a free thread takes `next`. `at_once` comes from the saved settings each time a thread looks for work, so a change counts at once; a lower number stops nobody, it only lets nobody new start.
- [ ] `news` closes when the last line thread has ended, not the first, since the desk waits for that when Hades closes. A thread that cannot go on ends all, as today.
- [ ] **Teammates.** Before each station, `drive` asks for `claim_of(task)` through a function it is given. If the claim is not free it returns with what it needs, and the thread calls `leave` with it. When the task goes on to a station of someone else, the claim before is given back first. The task stays `Queued` in the log meanwhile: waiting is not an event.
- [ ] A task whose claim became free goes on by itself, without a new job. No thread asks in a loop without sleeping; a window that stands still costs no processor time.
- [ ] **Merges.** The claim of a merge is held from the first look at the base branch until it is landed or the task has left Merge. When a merge moves the base branch, the other tasks of that project find out at their own Merge, as today, and are tested again.
- [ ] **Clean** waits until no thread is busy with the task, since a cancelled task's thread may still be ending. Test it.
- [ ] `recover` pauses a task that is `Running` in the log. Only the thread that is busy with a task may call it. Test that a second `Drive` for a running task does not pause it.
- [ ] Look for everything the threads now share that was used by one before: folders and file names of `Model.Curl`, pictures, the session's ID from the clock, the store under several writers. Make each safe, and list in your report what you looked at.
- [ ] **The daily limit.** `day.blood` counts the tokens of all `tokens_used` events since midnight, local time. If Blood offers no local midnight, say so in the report and use UTC. `Settings` gets the limit, and a session looks at it before each request, where it looks at the task's own limit. At the limit the task pauses with "The team used today's limit of 5,000,000 tokens. Raise it in Settings or go on tomorrow, then resume." Every other working task does the same at its own next request, and nothing new starts.
- [ ] The count must not read the whole log for each request: ask the database for the sum, with an index if it needs one. Old logs get the index without losing anything.
- [ ] The desk sends `News.Day` when the number changed, and not more than once a second.
- [ ] Tests with a stand-in model: two tasks run at once, one fails, the other goes on; two tasks of one teammate go one after the other; five wishes with two places never run three; two merges into one project; Hades closes while two work, and both are paused; the daily limit stops both. Use events and short waits, not long sleeps.
- [ ] Commit: `feat: several tasks run side by side, under one daily limit`

### Task 2: Limits and waiting on screen

**Files:** `pkg/app/settings_view.blood`, `pkg/app/config.blood` (`check_config`, `config_from`), `pkg/app/words.blood`, `pkg/app/tasks_view.blood`, `pkg/app/head_view.blood`, `pkg/app/gallery.blood`, `pkg/app/click_tests.blood`; their `_tests`.

- [ ] Settings, under Limits: "Tasks at once" (1 to 5) and "Tokens a day for the team" (1000 to 1,000,000,000). The rules are in `check_config` and `config_from`, with a sentence that says what to fix. Old settings files load with 2 and 5,000,000.
- [ ] Under them: "Used today: 1,240,000 of 5,000,000 tokens." It follows the news. At the limit it is in the colour of things that need the person.
- [ ] A task that waits because its teammate is busy says so in the head: "Ines is at work on Export tide tables first." It uses `waits_behind`. A task that waits for a place says "Waiting for a free place. 2 tasks run at once." Titles are cut. Neither is shown for a task that waits for the person.
- [ ] Work that `waits_behind` needs is done once when news arrives, not in each frame, if a list of 500 tasks shows a difference. Measure it.
- [ ] Gallery scenes `side-settings`, `side-limit`, `side-waits`, `side-place`, drawn at both sizes and looked at.
- [ ] Commit: `feat: settings for tasks at once and tokens a day, and a waiting task says for whom`

### Task 3: Goals in the engine and at the desk

**Files:** `pkg/engine/prompts.blood`, new `pkg/engine/goal.blood`, `pkg/engine/session.blood` (the submission and the opening), `pkg/app/desk.blood` (only what this task names), new `pkg/app/desk_goals.blood`; their `_tests`.

- [ ] **The planner of a goal** gets its own text: read the project, split the goal into the fewest parts that each make sense alone and can be tested alone, say in `brief` what that part's planner must know, name who builds each, and let a part wait only for earlier ones it really needs. Its `submit` takes `parts` with `title`, `brief`, `builder` and `after`, numbers from 0. A builder that is not set up is refused with the words of `builder_problem`. Every broken rule comes back as a sentence the model can act on, and the session goes on.
- [ ] **A part's own planner** sees the goal's `brief` in its opening, as information about the task.
- [ ] A builder the goal named is not replaced by the one a part's plan names. The rule is in the code; test it through `submit`, which must still succeed.
- [ ] **CreateGoal** works like `Desk.create`. **SubmitParts** and **ApproveSpecs** go through `record`. `ApproveSpecs` approves a spec only while its task has exactly the `events` the person saw. The others stay untouched, and one sentence says how many changed since.
- [ ] **Starting parts.** After each look at the log, the desk starts what `due_parts` names for approved goals. It writes the event only if the ID has none yet (`append_after` with 0), so also a second start of Hades makes no second task. The part starts from the newest commit of the base branch. Then it is driven like any task.
- [ ] A part that cannot start, for example because the branch is gone, is told to the person once and tried again after the next change or the next start, not four times a second.
- [ ] A part never steals the screen: the open task stays open. A new goal opens like a new task.
- [ ] A message to a finished goal starts a follow-up from the newest commit of the base branch, not from the goal's old one.
- [ ] Tests with a stand-in model: a goal of three parts, the second waiting for the first, from `CreateGoal` until all three are merged; Hades closed and opened again in between; a cancelled first part blocks the second, and reopening it frees it; a stale spec is not approved.
- [ ] Commit: `feat: a goal becomes parts, and its parts start by themselves`

### Task 4: Goals on screen

**Files:** `pkg/app/new_task_view.blood`, `pkg/app/update.blood`, new `pkg/app/goal_state.blood`, new `pkg/app/goal_view.blood`, `pkg/app/spec_view.blood` (one line to reach it), `pkg/app/rail.blood`, `pkg/app/tasks_view.blood`, `pkg/app/words.blood`, new `pkg/app/gallery_goals.blood`, `pkg/app/gallery.blood` (one line to reach it), `pkg/app/click_tests.blood`; their `_tests`.

- [ ] **New task** has the choice "One task" or "A goal". With a goal, the title's field asks "What do you want to reach", with the example "add accounts", and the button says "Create goal".
- [ ] **The list of parts** stands in the Spec tool of an open goal: number, title, brief, who builds with portrait and name, and "after 1 and 2". While it waits for the person, each part has a menu for who builds and a button that removes it (`without_part`). Both send the whole new list with `SubmitParts`. The last part has no such button.
- [ ] Approve and Reject are those of a spec. The approval says what follows: "Hades starts 2 tasks now, and 1 when they are merged."
- [ ] **After the approval** each part shows where it stands, from `part_stands`: "Waits for 1", "1 was cancelled. Reopen it to go on", or its task's station and state. A press opens the task.
- [ ] When two or more specs of one goal's parts wait for the person, the goal shows "Approve 3 specs", with their titles above it, and sends exactly those as `SeenSpec`. Merge stays one by one.
- [ ] A goal's line shows only Spec. An approved goal says "Approved" and "2 of 3 parts merged", never "Merged". It counts as finished in the list only when its parts are.
- [ ] In the task list a part stands under its goal, indented, in the order of the parts. Rows keep their height, and a project without goals looks as it does today.
- [ ] A part's head names its goal, and a press opens it.
- [ ] All titles and briefs are an agent's text: cut, and on one line where one line is meant.
- [ ] Gallery scenes `goal-new`, `goal-parts`, `goal-one-part`, `goal-running`, `goal-blocked`, `goal-specs`, drawn at both sizes and with a dock 360 points wide, and looked at.
- [ ] Commit: `feat: a goal and its parts on screen`

---

### After the four (the orchestrator)

- [ ] Merge, look at all scenes, and run the checks of section 7 of the design in a real window with the stand-in model.
- [ ] One real goal of three small tasks goes to Merge, with its token use written down. It costs the person's tokens, so ask first.
- [ ] Measure the processor time of a window that stands still while tasks wait: at most 5% of a core.
