# Finish what is begun: the daily limit, and two small faults

The person said: a limit must not hinder a goal or a task that is at work; it should complete.

## Decision

- The **daily limit** decides only whether something *new* starts. Work that has begun runs to its end, also
  when that goes over the limit: every further station of a task, and every part of an approved goal.
- The **limit per task** stays as it is. It is the only thing that stops an agent that runs in circles, and
  Resume allows as many tokens again.
- A new task or goal over the limit is paused before its first request, with the reason. **Resume starts it
  anyway**: the person has weighed it, and is not asked again.

## 1. The daily limit

**Files:** `pkg/engine/session.blood`, `pkg/engine/day.blood`, `pkg/app/settings_view.blood`; their tests,
and the daily limit test in `pkg/app/line_more_tests.blood`.

- [ ] Remove the daily check from the loop in `Session.run`. In `run_station`, before `.StationStarted` is
  recorded, pause (with `settle`, as for a missing model) a task that has not begun while
  `used_today()? >= config.day_tokens`.
- [ ] A task **has begun** when any of these is true: its station is not Spec; it has used tokens; `part_of`
  is not empty; its log holds a `Resumed` or `Reopened`. Read the log only when the others are false and the
  limit is reached. One small function, with a test for each of the cases.
- [ ] `day_limit_words`: "The team used today's limit of 5,000,000 tokens, so nothing new starts. Resume to start this anyway, or wait until tomorrow."
- [ ] Settings, under "Used today": the hint `used_hint` becomes "At the limit nothing new starts, but work that has begun is finished. Text a service still remembers and reads again is not counted, though it may cost a little."
  `turns_hint` becomes "Agents continue in fresh batches automatically; only the tokens per task or Stop pauses them."
  Both wrap in a narrow window.
- [ ] Correct every comment that still says that everyone pauses.
- [ ] Tests with a stand-in model: a task at work crosses the limit in the middle of a station and goes on to
  the next station by itself; an approved goal that crosses the limit during its first part still starts
  and finishes the other parts; a new task and a new goal over the limit pause without one request; Resume
  starts them, and they are not paused for the limit again; the limit per task still pauses.

## 2. A part names all it waits for

**Files:** `pkg/core/goal.blood`, `pkg/app/goal_state.blood`, `pkg/app/goal_view.blood`; their tests.

- [ ] `PartStand.Waits` holds every earlier part that is not merged yet, in the order of `after`.
- [ ] The words: "Waits for 1", "Waits for 1 and 2", "Waits for 1, 2 and 3". One function makes the list of
  numbers, and `after_words` in `goal_view.blood` uses it too.

## 3. No look at a page where there is none

In a project without an app, the reviewer called `look_at_page`, and the step was shown as failed.

**Files:** `pkg/engine/page.blood`, `pkg/engine/session.blood`, `pkg/engine/prompts.blood`,
`pkg/app/preview_runs.blood`; their tests.

- [ ] The service `Page` gets `fn has_app(task: str) -> bool`. `NoPage` says no. `AgentPage` says yes when the
  task's app is not `Off`, or the project has an agreed command, or `app_plan` of the task's worktree names a
  command. Errors while finding out mean yes, so that a real app is never hidden.
- [ ] `Session.tools` offers `look_at_page` only when `Page.has_app` says yes. It is asked again for each
  request, so a builder who makes an app gets the tool. It must stay cheap: no `git` and no process for it. If opening
  the workspace runs `git`, take the worktree's folder another way.
- [ ] The prompts of the builder and the reviewer say "use `look_at_page` before `submit` if you have it". The
  designer's says what to do without it.
- [ ] Tests: the tool is offered with an app and not without one; it appears once the app is made; an app
  that is there but was never started still answers with its sentence for the person.
