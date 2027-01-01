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
program and its tokens still add to the day's total. OpenCode and Pi continue the same conversation to correct it;
Codex starts a fresh run.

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
- **Limits.** **Tokens per task** counts only for Hades's own built-in engine, so Hades sets no per-task
  token limit for Codex and never stops a Codex run for tokens. The **Tokens a day for the team** limit
  holds back new tasks only; a task that has begun keeps going. Codex's input and output token counts are
  still added to the task's log and the day's total. The station stops only when Codex sends no output for
  three times **Minutes per command**, with a reason saying how long Codex said nothing, so a long run
  that keeps working is not cut off. A person can pause or cancel the task while Codex runs, but then
  Codex reports no usage, so the tokens of that run are not counted.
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

- **Sign-in.** OpenCode uses the credentials in its own `auth.json`, saved by `opencode auth login`. This is separate from the OpenCode Go key in Settings, which is used only by the built-in harness. Hades copies only that OpenCode record into its kept data folder before each run, writes a refreshed record back afterward if OpenCode refreshed `auth.json`, and removes it again after every run, also when the run failed, was stopped or could not start. OpenCode also stores its logins in credential tables in its session database; Hades clears those rows (and other account and secret rows in that database) after every run, and at start clears any login record a crash left in a kept folder. After cleaning, Hades searches every remaining file in the kept folder for the secret values from the copied and refreshed `auth.json`; if any row, free page or log could not be proven clean, Hades deletes the whole kept folder so the next run starts fresh. The conversation rows stay when the folder is clean. OpenCode 2.7 refreshes OAuth tokens in its credential table, not in `auth.json`; Hades clears those refreshed rows and does not write them back.
- **PATH and tools.** An app opened from the Dock has a short PATH, so Hades gives OpenCode its own tool folders, the toolchain folders from Settings, Homebrew and the usual user tool folders (including `~/.vite-plus/bin`, `~/.local/bin`, `~/.bun/bin` and `~/Library/pnpm`) on PATH.
- **Program lookup.** Hades checks `HADES_OPENCODE`, then `~/.opencode/bin/opencode` (and Homebrew
  locations on macOS), then `opencode` on `PATH`. `settings.json` may set `opencode_path`.
- **Model.** OpenCode expects `provider/model`. Hades builds that from a role's provider and model, for
  example `opencode-go/glm-5.3-flash` or `opencode/deepseek-v4.1-flash-free`. A ChatGPT role is left to
  OpenCode's own default instead of passing an OpenAI-style ChatGPT model ID. Empty role model also lets
  OpenCode choose. The AI picker lists only the models you added to **My models** in Settings that
  OpenCode's own sign-in also offers; its other signed-in models stay hidden.
- **Isolation.** Hades gives OpenCode one kept folder for each task, station and program in Hades' own data
  folder, outside the task's worktree and the private folder its command sandbox may write, readable only by
  the owner's account (mode 0700 on Unix). Its `data` folder holds the OpenCode session database and auth
  copy; `config`, `cache`, `state`, `home` and `tmp` are made new for every run in a temporary folder that
  is deleted afterwards, with a minimal `opencode.json`. User config, plugins, MCP servers and project
  config (`OPENCODE_CONFIG_PROJECT_DISABLE=1`) are left out. Hades deletes the task's kept folders when it
  is merged, cancelled or deleted, when Start fresh deletes the tasks, and **Begin again** deletes them on a
  paused task.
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
  OpenCode's `input` already leaves cached text out. **Tokens per task** counts only for Hades's own
  built-in engine, so Hades sets no per-task token limit for OpenCode and never stops an OpenCode run for
  tokens; its tokens still add to the task's log and the day's total. The **Tokens a day for the team**
  limit holds back new tasks only; a task that has begun keeps going. The station stops only when
  OpenCode sends no output for three times **Minutes per command**, with a reason saying how long
  OpenCode said nothing, and can be paused or cancelled by a person. OpenCode's own subagents are denied,
  because it does not report their tokens.
- **Session and tools.** OpenCode runs with its own tools and shell. Hades notebook, page-look, subagent
  and Hades permission tools are not bridged. The same station of the same task continues its OpenCode
  conversation after a pause and resume, a refused hand-in, failed tests sent back to Build, a lost
  connection or a restart of Hades, while the program, model and teammate owning the station are unchanged.
  A new run of Review starts fresh, while correcting a refused hand-in inside that run continues. A changed
  model, program or teammate, a missing or damaged conversation, or **Begin again** starts fresh. At the
  start of a continued run the program is told, without the system text, that it worked on this before in
  the same conversation and is given the whole task opening as it stands now (goal, criteria, plan, the
  reason it was sent back, messages from people, asked comments and the current failure or diff) plus the
  hand-in contract. Inside one run, correcting a refused hand-in is told only the refusal and the contract;
  a retry after a lost connection is told only to go on, any new messages from people, and the contract.
  A passing error (a dropped connection, overloaded service, 429 or a 5xx) is retried up to three times,
  after 5, 15 and 45 seconds, continuing the same conversation; a used-up plan, a refused login or an
  unknown model is never retried. Without a conversation to continue, Hades retries only if the run changed
  no files. Waiting ends at once when a person stops the task. If a kept conversation cannot be opened,
  Hades drops it and starts fresh once with the full instructions. The task shows one quiet line,
  **Continued the earlier conversation** or **Began again: the earlier conversation could not be opened**.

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
  anything your account can. Extensions, MCP servers, skills, prompt templates and project files are
  switched off for these runs. Pi's session lives in one kept folder for each task, station and program
  in Hades' own data folder, outside the task's worktree and sandbox-writable private folder, readable only
  by the owner's account (mode 0700 on Unix), using `--session-dir` and `--session-id`; the person's own
  saved sessions are not loaded. Hades deletes the task's kept folders when it is merged, cancelled or
  deleted, when Start fresh deletes the tasks, and **Begin again** deletes them on a paused task.
- **Submission, limits and errors.** These work as for OpenCode: no per-task token limit, only the daily
  limit's hold on new tasks and the limit on silence. Cached input is not counted, and an error that Pi
  recovers from by trying again does not stop the task. Pi continues its kept conversation on the same
  terms as OpenCode: after a pause, refused hand-in, failed tests sent back to Build, lost connection or
  restart, for the same program and model; a new run of Review starts fresh; a missing or damaged
  conversation starts fresh once with the full instructions; and a passing error is retried up to three
  times while a used-up plan, refused login or unknown model is not.
