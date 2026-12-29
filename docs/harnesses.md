# Agent harnesses

Hades owns the task, worktree, stations, rules, event log, approvals and merge gate. The program that
runs each station's model loop is a harness. The built-in harness uses the models and keys in Settings.
The external harnesses let Codex CLI or OpenCode own the conversation loop, context and tools while
Hades keeps the same control plane around them.

## Codex CLI (preview)

In **Settings → General → Agents run in**, choose **Codex CLI** and save. Hades then runs Spec, Plan,
Build and Review through `codex exec --json`; Test and Merge still run in Hades as before.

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
  and event log as the built-in loop. For Build, Codex edits the worktree; Hades commits it after Codex
  finishes.
- **Limits.** Hades passes its task token limit to Codex and stops the process when a completed turn
  reports enough uncached input plus output to cross it. Because Codex reports usage at the end of a
  turn, the limit may pause the station only after that turn has already spent tokens. The station also
  has a time limit of three times **Minutes per command**. A person can pause or cancel the task while
  Codex runs.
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

In **Settings → General → Agents run in**, choose **OpenCode** and save. Hades runs Spec, Plan, Build and
Review through `opencode run --standalone --format json --auto`; Test and Merge stay in Hades as before.

- **Sign-in.** OpenCode uses the credentials in its own `auth.json`. Hades copies only that record into an
  isolated temporary data folder and writes a refreshed record back afterward.
- **Program lookup.** Hades checks `HADES_OPENCODE`, then `~/.opencode/bin/opencode` (and Homebrew
  locations on macOS), then `opencode` on `PATH`. `settings.json` may set `opencode_path`.
- **Model.** OpenCode expects `provider/model`. Hades builds that from a role's provider and model, for
  example `opencode-go/glm-5.3-flash` or `opencode/deepseek-v4.1-flash-free`. A ChatGPT role is left to
  OpenCode's own default instead of passing an OpenAI-style ChatGPT model ID. Empty role model also lets
  OpenCode choose.
- **Isolation.** Hades gives OpenCode temporary `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_CACHE_HOME` and
  `XDG_STATE_HOME` folders with a minimal `opencode.json`. User config, plugins, MCP servers, project
  config (`OPENCODE_CONFIG_PROJECT_DISABLE=1`) and the OpenCode session database are left out. The
  temporary folders are removed when the station ends.
- **Permissions and tools.** `--auto` lets OpenCode run tools without asking the person, except permissions
  explicitly denied by OpenCode's own configuration. Hades's approval popups, network decisions, `.git`
  protection and project profile rules do not wrap OpenCode. OpenCode is not inside Hades's built-in
  command sandbox.
- **Submission.** OpenCode's final text must contain one JSON object matching the station's `submit`
  schema (or a `parts` object for a split). Build may use a plain-text summary and Hades commits the
  worktree. The same validation, event log, token counting and station transitions apply as for the
  built-in loop.
- **Limits.** Token counts come from OpenCode's `step_finish` events; reasoning tokens count as output and
  cached input is removed. Hades stops the process when a completed step crosses the task's token limit,
  so a step can overshoot before Hades sees it. The station also has a time limit of three times
  **Minutes per command** and can be paused or cancelled by a person.
- **Session and tools.** OpenCode runs with its own tools and shell. Hades notebook, page-look, subagent
  and Hades permission tools are not bridged, and a paused/resumed station starts a fresh OpenCode
  session.
