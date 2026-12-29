# Agent harnesses

Hades owns the task, worktree, stations, rules, event log, approvals and merge gate. The program that
runs each station's model loop is a harness. The built-in harness uses the models and keys in Settings.
The Codex CLI harness lets the Codex CLI own its conversation loop, context and tools while Hades keeps
the same control plane around it.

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
