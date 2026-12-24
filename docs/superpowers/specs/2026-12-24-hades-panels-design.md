# Hades: launch, workspaces, panels and people

Date: 2026-12-24. Status: approved. Part 1 is built; parts 2 to 5 are not.

This replaces section 10 (Desktop app) of `2026-12-23-hades-step-1-design.md` and the earlier
look document, which is gone. The engine, the event log, the six stations and the safety rules do not change.

## 1. Purpose

Hades stops looking like a chat with an agent. The window becomes a set of panels, one for each thing
a person wants to see, inside a tab for each project. People and agents are visible wherever they work.

### Order of work

Each part ends with something that works and gets its own plan.

1. **Launch and setup.** Splash, first-run setup, and a window that explains why Hades cannot start.
   Then **sign-in**, with its own design in `2026-12-24-charon-login-design.md`.
2. **One real task.** A person takes a small task from Spec to Merge with a real model. What breaks is fixed
   before more is built on top. This spends the person's API credit, so the person starts it.
3. **Workspaces and panels.** Project tabs, the panel layout, the new colours, and avatars for the person
   and the agents on this Mac.
4. **Live teammates.** A small server the team runs. It gets its own design first.
5. **Panels made by agents.**

Mobile stays after these.

## 2. Launch

| Situation | What the person sees |
|---|---|
| First launch | Splash, then setup |
| Setup was left half done | Splash, then the first unfinished step |
| Every launch after | Splash, then the last project, layout and task |
| Hades cannot start | A window that says why and what to do |

- The splash shows the name and six bars that fill, one for each station. It stays while the log and
  settings load, for at least 0.8 seconds so that it does not flash. With Reduce Motion the bars are
  simply full.
- Signing in is offered first and can be skipped, because tasks on one Mac need no server. The session and the
  keys stay in the Keychain and settings in the data folder, so nothing is asked twice.
- Today a broken settings file or a second running copy only prints to the terminal, and no window opens.
  Both must show a window. It offers **Quit**, and **Show the file** when a file is the cause. Hades never
  deletes or resets a broken file by itself.

## 3. Setup

| Step | Asks for | Finished when | Can be skipped |
|---|---|---|---|
| Sign in | Google or GitHub, in the browser | The accounts server knows the person | Yes |
| You | Name and avatar colour, filled in from the account | The name is 1 to 40 characters after trimming, with no control characters | No |
| A model | OpenRouter, Claude or an OpenAI-compatible server, its address, a model name, and a key | A short test request succeeds | Yes |
| A project | A folder, from the Mac's own folder picker | The folder is the top of a Git project with at least one commit | Yes |
| Your team | An invite link | Joined | Yes |

- **Your team** appears only once part 4 is built. Until then setup has three steps
  after **Sign in**, which stands alone in the middle of the window.
- The key goes from the clipboard to the Keychain, as it does in Settings today. It is never shown, logged
  or held by the window. A local server may need no key.
- One model is used for all three agents. Settings can give each agent its own later.
- OpenRouter is offered first, because one key reaches almost every model. It takes OpenAI-style requests, so
  it needs no code of its own except two things: Claude's conversation is cached only when asked for, and a
  model's reasoning is sent back with its tool calls.
- Mastra is not used. It is an agent framework in TypeScript, and Hades has its own agent loop, with its own
  gates, limits, sandbox and log. Using it would add a second runtime and a second loop.
- The test request costs a few tokens. The step says so.
- Which step comes next is worked out from what is saved. There is no separate "setup finished" flag that
  could disagree with it. The exception is a skipped step, which is saved as skipped so that it is not
  asked at every launch.
- A skipped step comes back as one button at the place that needs it: **Connect a model** in an agent's
  panel, **Open a project** in an empty window.
- An install from before this change has no name, so it sees **You** once. Its other settings are kept.

## 4. Workspaces

- A workspace is one repository on this Mac, with its own tasks, open task and panel layout. Opening the
  same repository twice goes to the tab that exists.
- Tabs sit at the top or at the left side. The person chooses, and the choice holds for all workspaces.
- A tab shows the project's name, who is in it, and a red dot if a task in it needs the person.
- Closing a tab hides the project. Its tasks stay in the log, running tasks go on, and opening the
  repository brings them back. If tasks are running, Hades says so before closing the tab.
- Tasks from before this change are grouped by their repository, so none disappears.
- If the folder was moved or deleted, the tab stays. Pointing it to the new place comes later.

## 5. Panels

Built in: Tasks, Agent (one for each of Planner, Builder and Reviewer), Change, Tests, History, Files,
Terminal, Spec and plan. Settings and New task open as panels too.

- Files is read only. Terminal shows the commands the agents ran and their output. It is not a shell.
- Panels stand in columns, and a column can hold several panels, one above the other. A workspace can
  switch to rows, where the same arrangement is turned on its side.
- Everything always fits the window. Every kind of panel has a least size. When they do not all fit, the
  column used longest ago folds to a strip in its place. It opens again when there is room. The panel in
  use never folds by itself, and at least one panel is always open.
- A column too short for all its panels shows only the title of those used longest ago.
- When the open task moves to another agent's station and that agent has no panel, the agent panel used last
  shows that agent, in the same place. A person who opened several agents keeps them all.
- A person can move a panel by its title, resize by the gap, fold, close, and let one panel fill the
  window. Each of these also has a keyboard shortcut and a name for screen readers.
- The layout is saved for each workspace half a second after the last change, and when Hades quits. A
  layout file that cannot be read is moved aside, the standard layout is used, and a notice says so.
- Long code lines scroll sideways and never wrap.
- A finished task has no message box.

The bar at the bottom opens a panel by name or sends a message to the agent at the open task's station.
It says which of the two Enter will do.

### The window as it is now stays the starting point

The person likes the window of 2026-12-24 and does not want panels to disturb it. This goes before anything
else in sections 4 to 6, and before the picture that was approved earlier.

- Until a person moves something, Hades looks as it does today: the tasks on the left, the agent's session in
  the middle, the change on the right with its tabs for tests and history, and the task's name, line and
  buttons above them. Same places, sizes, spacing and colours.
- A panel has a small handle in the empty strip at its top, which shows only while the pointer is there or the
  keyboard is on it. Dragging it moves the panel, pressing it opens a menu with everything else. Nothing shifts
  and nothing is covered. No boxes are added around panels.
- New task and Settings stay as they are, on the whole right side, and are not panels.
- One agent's panel shows the whole session, as today. Only with two or more does each show its own part.
- With one project there are no tabs. With a second one they use the empty strip beside the window's own buttons.
- Files, Terminal and the other new panels open only when a person asks for them.
- The message box stays where it is, in the session. There is no bar at the bottom. One small button beside
  Settings opens a menu of all panels. It is the only new thing on the screen.
- **Back to the standard layout** undoes every change to the panels in one step.
- The new window is compared with pictures of today's at 1080 x 700 and 1360 x 860, and the person sees both
  before it is merged.

## 6. People and agents

A round avatar is a person and a square one is an agent. Its letter and tooltip give the name, so colour is
never the only sign. The same presence shows at five levels: workspace tab, task, station, panel, and line
of code.

In part 3 this shows the person and the agents of this Mac. An agent is in the panel that matches its last
recorded action, for example Tests while tests run. Hades never invents a position it does not know.

Part 4 adds teammates. Decided: the team runs one small Hades server on a spare Mac or a rented server, and
people join with an invite link. Its design must settle who may approve what, what happens offline, which
code and logs leave a Mac, how an invite is revoked, and how traffic is encrypted. Presence is sent live
and is never written to the event log.

## 7. Panels made by agents

- An agent describes a panel with ready-made parts: heading, text, table, list, checklist, code, bar chart,
  progress and button. Hades checks the description and draws it. An agent never supplies code to run in
  the window.
- A panel says which agent made it, and only that agent can change it.
- A button in such a panel can only put a message to the agent in the bar at the bottom. The person sends
  it. It cannot approve, merge, allow the network or change a setting.
- An agent cannot move, cover, fold on purpose or close a person's panels unless the person asks.
- Limits: 5 open panels for each agent, 200 rows in a table, 64 KB for each description.

## 8. Look

The window is black, grey and white. Red is rare, so it is always worth looking at.

| Colour | Value | Used for |
|---|---|---|
| Black | `#000000` | The window and every panel |
| Lift | `#1A1A1A` | Hover |
| Chosen | `#242424` | The open task |
| Line | `#2B2B2B` | Panel borders |
| Grey | `#9A9A9A` | Quiet words |
| White | `#F2F2F2` | Words, the open tab, finished stations at 55% |
| Blood red | `#DC2626` | The current station, the one main button |
| Bright red | `#FF4A43` | The words and dots that say something needs the person |

- The panel in use has a light grey border, not a red one.
- Added and removed lines use very muted green and red, always with `+` and `-`.
- People's avatars are the only other colours.
- Titles use Avenir Next Condensed, which every Mac has. Everything else uses the system face, and code
  the monospaced one.
- Panels glide when they move, and an avatar travels to the panel it goes to. With Reduce Motion both
  simply change place.

### Rules that stay

- Colours are defined only in `pkg/app/look.blood`. Colour never stands alone: the same fact is always in words.
- Every button is an `action(...)`, with at most one `.Main` on a screen. `.Danger` is only for what cannot
  be undone or refuses something. Every field is an `entry(...)` with its name above it.
- Sentence case. No all-caps labels, no dots or dashes between facts, no arrows on buttons.
- Motion answers a person or shows a change of state. With Reduce Motion (`State.still`) nothing moves on its own.
- Every control stays on screen at 1080 x 700 and 1360 x 860, whatever the length of the content, and says
  its name to a screen reader. Text from a model or a person is never cut without a way to read all of it.

## 9. How it is built

- `Config` gains the person's name, colour and skipped steps, each with a default, so existing settings
  files still load.
- Workspaces and layouts are saved in `workspaces.json` in the data folder, separate from settings.
- The layout is a pure function: columns, least sizes, use order and window size in, one rectangle for
  each panel out. It draws nothing, so its rules can be tested directly.
- The event log and `hades.core` do not change in parts 1 to 3. Nothing about windows goes into the log.
- The existing drawing code for tasks, session, change, tests, history and settings moves into panels.

## 10. Testing

- Launch: each row of the table in section 2, including a broken settings file and a second copy.
- Setup: every step finished, skipped, and resumed after quitting.
- Layout: for many window sizes and orders of actions, no panel overlaps another or leaves the window,
  nothing is smaller than its least size, the panel in use is open, and the window is filled.
- Old settings files and old tasks still load.
- Every screen is drawn to a picture and looked at, at the smallest and the usual window size.

## 11. Risks

- Hades has never finished a task with a real model. That is why part 2 comes before the panels.
- Blood's library seems to have no sideways text. Folded strips may use an icon and stacked letters.
- The interactive mockup proves the layout rules, not Blood's speed with many live panels. Part 3 starts by
  measuring that.
