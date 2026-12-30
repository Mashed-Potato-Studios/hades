# Agent harnesses

Hades owns the task, worktree, stations, rules, event log, approvals and merge gate. The program that
runs each station's model loop is a harness. The built-in harness uses the models and keys in Settings.
The external harnesses let Codex CLI, OpenCode or Pi own the conversation loop, context and tools while
Hades keeps the same control plane around them.

## Switching AI from the message box

Each task has an AI chip at the left of its message box. It shows the logo of the program that runs the
task, and the model's name when one is pinned. Press it to open the picker without leaving the task or opening Settings.

- The new task form has the same chip in its text box. What you choose there is recorded with the task, and the
  parts of a goal get it too. The next new task starts from Settings again.
- **Run agents with** shows each harness by its logo and chooses one for this task only: **Built in**,
  **Codex**, **OpenCode** or **Pi**. Settings → General → Agents run in sets the default for new tasks.
- **Model** chooses **Per-teammate** (the usual models from Settings) or one model that then runs every
  agent of this task. Built in lists **My models**. For Codex, OpenCode and Pi, Hades asks the program
  itself each time the picker opens, so the list is what your sign-in there can use. Asking runs no model
  and costs no tokens. A long list has a search field.
- **Effort** says how hard the model thinks. It offers only what the chosen model takes, and **Default**
  leaves it to each teammate's setting or the program. OpenCode takes an effort only with a chosen model.
- Nothing changes until you press **Use**, so harness, model and effort switch together and a running
  station starts again only once. Escape or a click outside leaves the task as it was.
- The choice is kept in the task's log, so it survives closing Hades and stays with that task. It does
  not change another task or the saved default.
- On a running task, using a different AI stops the current station and starts it again with the new
  AI. On a paused task, it applies when you resume or send a message. While a permission or network
  question is open, answer it first.
- **Codex CLI, OpenCode CLI and Pi CLI (preview)** keep their own sign-in, tools, isolation and limits wherever
  they are chosen. A task switched to one of them follows the same safety boundary described below.

## What is left of your plans

The line at the bottom of the window says how much is left of your Codex and OpenCode Go plans, such as
**Codex 71% left**, with each plan's own mark beside it. A plan has several limits, and the line shows the
one that runs out first. Press it to see every limit, under the same marks, with what is used, what is left
and when it resets.

- Hades asks every five minutes, and every minute while the panel is open. Asking runs no model and costs no tokens.
- Codex is asked through your own Codex CLI and its sign-in.
- OpenCode Go is asked at the address [OpenCode documents](https://opencode.ai/v2/docs/console/go), with the Go key
  from Settings, or else the one from OpenCode's own sign-in.
- A plan that does not answer keeps its last numbers, and the panel says that they are old.

## When Hades refuses an answer

Hades checks what Codex, OpenCode or Pi hands in. An answer that breaks a rule goes back to the program with the
reason and the refused answer, up to two times, before the task is paused. Each correction is a new run of the
program and counts toward the same token limits.

## Codex CLI (preview)

Choose **Codex CLI** from a task's message box, or set it as the default in
**Settings → General → Agents run in**. Hades then runs Spec, Plan, Build and Review through
`codex exec --json`; Test and Merge still run in Hades as before.

- **Sign-in.** Codex uses the ChatGPT or API login kept by the Codex CLI. Hades does not store a second
  ChatGPT token and does not need a model key in Settings for Codex roles. Run `codex login` once if the
  CLI is not signed in.
- **Program lookup.** Hades looks first at `HADES_CODEX`, then (on macOS) the Codex CLI bundled with the
  ChatGPT app, then `codex` on `PATH`. `settings.json` may also set `codex_path`. The bundled CLI is
  preferred on macOS because a Homebrew install can be much older.
- **Model.** If a role has a model name in Settings, Hades passes it to Codex with `-m`. Leave the role's
  model empty to let Codex choose its own.
- **Submission.** Codex must finish with a JSON object matching the station's `submit` schema. For Spec
  with splitting allowed, an object with `parts` hands in a split instead. Build may reply with a plain
  summary if it has no structured summary. Hades validates and records the result through the same rules
  and event log as the built-in loop, and shows it as the usual hand-in line rather than raw JSON. For
  Build, Codex edits the worktree; Hades commits it after Codex finishes.
- **Limits.** Hades passes what is left of the task's or the day's token limit, whichever is less, and
  stops the process when a completed turn reports enough uncached input plus output to cross it. Because Codex reports usage at the end of a
  turn, the limit may pause the station only after that turn has already spent tokens. The station also
  has a time limit of three times **Minutes per command**. A person can pause or cancel the task while
  Codex runs, but then Codex reports no usage, so the tokens of that run are not counted.
- **One agent.** Codex's own subagents and goals are switched off, so one station is one agent.
- **Usage and errors.** Codex's input and output token counts are added to the task's token log. A
  failed turn, usage limit, non-zero exit or missing final submission pauses the task with Codex's
  message; it does not start a new run.

### What is isolated and what is not

Hades gives Codex a temporary `CODEX_HOME` containing a copy of only the CLI's `auth.json` and a minimal
`config.toml` (`approval_policy = "never"`). The person's Codex `config.toml`, plugins, hooks and MCP
servers are not loaded. If Codex refreshes the login, Hades writes the refreshed record back to the
person's `CODEX_HOME`. The temporary folder is removed when the station ends.

Codex itself is not run inside Hades's built-in macOS, Linux or Windows command sandbox. Codex applies
its own sandbox: `read-only` for Spec, Plan and Review, and `workspace-write` for Build. Hades's network
permission rules, `.git` write protection, approval popups and project profile rules do not wrap the
Codex process. Its temporary auth copy is only as private as the task's private folder, and Codex can
read files the user account can read. Do not use the Codex harness on a machine where a task's model
process must be isolated from the rest of the account.

Hades's own notebook, page-look, subagent and permission tools are not bridged into Codex yet. Codex
runs its own tools and shell, and each station starts a fresh Codex session; a paused and resumed
station starts again with the task's opening, rules and notes rather than resuming the old Codex
thread. Codex must be a current CLI that supports `exec --json`, `--sandbox`, `--cd` and
`--output-last-message`.


## OpenCode CLI (preview)

Choose **OpenCode CLI** from a task's message box, or set it as the default in
**Settings → General → Agents run in**. Hades runs Spec, Plan, Build and Review through
`opencode run --standalone --format json --auto`; Spec, Plan and Review use OpenCode's read-only **plan** agent, and Build uses its default agent. Test and Merge stay in Hades as before.

- **Sign-in.** OpenCode uses the credentials in its own `auth.json`, saved by `opencode auth login`. This is separate from the OpenCode Go key in Settings, which is used only by the built-in harness. Hades copies only that OpenCode record into an isolated temporary data folder and writes a refreshed record back afterward.
- **PATH and tools.** An app opened from the Dock has a short PATH, so Hades gives OpenCode its own tool folders, the toolchain folders from Settings, Homebrew and the usual user tool folders (including `~/.vite-plus/bin`, `~/.local/bin`, `~/.bun/bin` and `~/Library/pnpm`) on PATH.
- **Program lookup.** Hades checks `HADES_OPENCODE`, then `~/.opencode/bin/opencode` (and Homebrew
  locations on macOS), then `opencode` on `PATH`. `settings.json` may set `opencode_path`.
- **Model.** OpenCode expects `provider/model`. Hades builds that from a role's provider and model, for
  example `opencode-go/glm-5.3-flash` or `opencode/deepseek-v4.1-flash-free`. A ChatGPT role is left to
  OpenCode's own default instead of passing an OpenAI-style ChatGPT model ID. Empty role model also lets
  OpenCode choose. The AI picker lists only the models you added to **My models** in Settings that
  OpenCode's own sign-in also offers; its other signed-in models stay hidden.
- **Isolation.** Hades gives OpenCode temporary `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_CACHE_HOME` and
  `XDG_STATE_HOME` folders with a minimal `opencode.json`. User config, plugins, MCP servers, project
  config (`OPENCODE_CONFIG_PROJECT_DISABLE=1`) and the OpenCode session database are left out. The
  temporary folders are removed when the station ends.
- **Permissions and tools.** `--auto` lets OpenCode run tools without asking the person, except permissions
  explicitly denied by OpenCode's own configuration. Hades's approval popups, network decisions, `.git`
  protection and project profile rules do not wrap OpenCode. OpenCode is not inside Hades's built-in
  command sandbox.
- **Web search.** OpenCode normally asks once which search service to use, and nobody can answer that during a
  station. Hades therefore lets OpenCode pick any search service it can reach (`websearch.provider` is `random`), so a
  choice made in your own OpenCode is not used here.
- **Submission.** OpenCode's final text must contain one JSON object matching the station's `submit`
  schema (or a `parts` object for a split). Build may use a plain-text summary and Hades commits the
  worktree. The same validation, event log, token counting and station transitions apply as for the
  built-in loop, and the result appears as the usual hand-in line rather than raw JSON.
- **Limits.** Token counts come from OpenCode's `step_finish` events; reasoning tokens count as output.
  OpenCode's `input` already leaves cached text out. Hades stops the process when a completed step crosses
  what is left of the task's or the day's limit, whichever is less, so a step can overshoot before Hades
  sees it. OpenCode's own subagents are denied, because it does not report their tokens. The station also has a time limit of three times
  **Minutes per command** and can be paused or cancelled by a person.
- **Session and tools.** OpenCode runs with its own tools and shell. Hades notebook, page-look, subagent
  and Hades permission tools are not bridged, and a paused/resumed station starts a fresh OpenCode
  session.

## Pi CLI (preview)

Choose **Pi** from a task's message box, or set it as the default in **Settings → General → Agents run
in**. Hades runs Spec, Plan, Build and Review through `pi --mode json --print`; Test and Merge stay in
Hades as before.

- **Sign-in.** Pi uses its own logins in `~/.pi/agent` (or `PI_CODING_AGENT_DIR`). Hades does not copy
  them: Pi reads and renews them in place. Run `pi auth login <provider>` once for each service. API keys
  that are only in your shell's environment are not passed on.
- **Program lookup.** Hades checks `HADES_PI`, then the usual user folders (and Homebrew locations on
  macOS), then `pi` on `PATH`. `settings.json` may set `pi_path`, which helps when Node comes from a
  version manager. The folder that holds `pi` goes first on its `PATH`, so it finds its own `node`.
- **Model.** Hades passes a role's or a pinned model as `provider/model` with Pi's names: a ChatGPT plan is
  `openai-codex`, Claude is `anthropic`, and OpenRouter, OpenCode Go and OpenCode keep theirs. For your own
  server, or an empty role model, Pi uses its default. The role's effort becomes `--thinking`.
- **Isolation.** Pi has no sandbox, and Hades's command sandbox, network decisions, `.git` protection and
  approval popups do not wrap it. Spec, Plan and Review get only `read`, `grep`, `find` and `ls`, so they
  have no shell and cannot change files. Build also gets `bash`, `edit` and `write`, which can reach
  anything your account can. Saved sessions, extensions, MCP servers, skills, prompt templates and project
  files are switched off for these runs.
- **Submission, limits and errors.** These work as for OpenCode. Cached input is not counted, and an error
  that Pi recovers from by trying again does not stop the task.
