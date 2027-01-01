# Agent profiles, permissions and subagents

Hades' stations are still Planner, Build, Test, Review and Merge, and its team is still the five teammates from
Settings. Project files can shape those agents, add read-only or restricted subagents, and say what needs a
person's approval.

## Agent profiles

A project can define agents in Markdown under `.claude/agents`, `.agents/agents`, `.opencode/agents` or
`.hades/agents`, or in `.hades/agents.json`:

```markdown
---
description: Reviews a change carefully
mode: all
steps: 8
model: anthropic/claude-sonnet
# or: hidden / true, to leave it out of the subagent list
permission:
  edit: deny
  bash:
    "*": ask
    "git status *": allow
---

Review the change and name concrete faults.
```

- The profile ID is the file name without `.md` (or `name:`), and the path is allowed to contain folders.
- Later folders win: `.claude`, then `.agents`, then `.opencode`, then `.hades`. `.hades/agents.json` wins over
  Markdown with the same ID.
- A profile whose ID matches a teammate (`planner`, `builder`, `back_end`, `designer`, `reviewer`) changes that
  teammate: its body is appended to the teammate's instructions, and its permissions, mode, steps and hidden flag
  are applied.
- Any other ID becomes a subagent profile. New subagents may only read and search unless their rules allow edit or
  shell work. They use the model named in `model`, matched against the team's configured models, or the parent's
  model when none matches.
- `mode` is `primary`, `subagent` or `all`. A new profile defaults to `subagent`.
- `steps` caps the child's model turns; `0` or absent uses 24. `hidden: true` keeps a profile out of the automatic
  subagent list.
- JSON profiles use the same fields: `id`, `description`, `mode`, `system` or `instructions`, `hidden`, `steps`,
  `model`, `permissions` (a list of `{action, resource, effect}` rules), or `permission` (an OpenCode-style map).
- Profiles are read from the task's base commit, like rules and skills. A task cannot add or change its own
  profiles by editing its worktree. Pull-request tasks read profiles from the branch they go into.

## Permissions

Profiles can carry ordered permission rules. The last matching rule wins, `*` matches any run of characters and `?`
matches one character. With no match Hades keeps its existing behavior and allows the call.

```yaml
permission:
  edit: deny
  bash:
    "*": ask
    "git status *": allow
    "git push *": deny
  read: allow
```

- Effects are `allow`, `ask` and `deny`.
- Actions are Hades' tool actions (`read`, `edit`, `shell`, `glob`, `grep`, `skill`, `subagent`, `todo`, `page`) or
  OpenCode's names (`bash`, `task`, `multiedit`, `todoread`, `todowrite`, `list`, `write`).
- The list form is also accepted in Markdown frontmatter and JSON:
  `- action: edit`, `resource: "*.env"`, `effect: deny`. A scalar such as `permission: deny` or an inline
  `permission: {edit: deny}` applies to all resources.
- `ask` pauses the running tool call and shows the person **Allow once** or **Refuse** in the task. Allowing counts
  once, for that call only. Refusing returns a failed tool result to the agent.
- Subagents cannot ask the person. An `ask` rule inside a subagent behaves like a refusal, with a message telling it
  to ask its parent or use another way.
- These profile rules layer after the built-in allow policy. They are separate from Hades' project and task
  permission levels for starting from a spec, using the network and merging on this computer.

## Background subagents

When at least one agent profile has mode `subagent` or `all`, the agent gets a `subagent` tool:

```json
{"agent":"explore","description":"look up the auth code","prompt":"Find how sessions are checked."}
```

- It starts the child and returns at once with a session ID. The report arrives later as a
  `<background-result kind="subagent" session="…" state="completed|failed" ...>` message in the parent's
  conversation. The parent should keep working rather than poll.
- Pass `session_id` to continue the same child conversation with another prompt. A child that is still running
  cannot be continued.
- A bounded pool of background workers runs children, so several can work at the same time. Each child gets its
  own provider session, workspace sandbox and filtered tool list.
- A child's edit and shell tools depend on its permission rules and on whether the parent's worktree is writable.
  Children never get the submit, split or page tools and cannot ask for network access. They can load the same
  project skills and follow the same project rules.
- Child tokens count toward the task and the team's daily total. A child stops when its step limit is reached or the
  parent's task stops.

## More tools

The worktree tools are still sandboxed: they see only the task's worktree, keep no secrets, and cannot reach the
network except through `run_command` with explicit approval.

- `read_file` reads lines of one file; `search` finds paths and lines containing literal text.
- `glob` finds paths matching a `*`/`?` pattern (optional `hidden`, `limit`, `path`).
- `grep` searches contents with a regular expression, or literal text with `literal: true`, with optional
  `include`, `case_sensitive` and `limit`.
- `edit_file` makes one or several `old`/`new` changes to one file at once, all or nothing, optionally with
  `replace_all`. `write_file` creates or replaces a whole file.
- `patch` applies `edit_file`-style fields to several files in one call, or deletes files with `delete: true`.
- `todo_write` keeps a task list (`pending`, `in_progress`, `completed`) in the conversation.
- `load_skill` loads a listed skill; `subagent` starts background children.

## Staying on task

- The planner chooses a small check that fits the task. Content-only work checks the file itself instead of
  building or starting the app, and does not add visual page checks unless the task changes a page.
- Builders use the tools the project already has, run the task's test command before submitting and only rerun it
  after changing files, and report failures outside the task instead of working around them or fixing unrelated code.
- The built-in engine does not pause for failed or idle work. When a tool fails in the same way 3 times, after
  5 failed tool calls without progress (a file change in Build, or handing in work at Spec, Plan or Review),
  after 30 tool calls without a file change (20 after the first change, 50 in a read-only station), or after
  150,000 tokens spent after the last file change without another change, it adds one short note to what the
  agent is told next, says to do something different or hand in with `submit` and what could not be done, then
  starts that count again. Only the same call with the same input and output failing 10 times without a file
  change stops the task for a person. The per-task token limit and a person's Stop still pause the task.
- A command that reaches the time limit is a failed tool result with its output so far and the limit, not a
  pause, so the agent can choose another way. A cut-off reply keeps its text; its tool calls are answered as
  not executed and never run. When a cut-off means the conversation is full, Hades sums up first and asks
  again once. When a command's output is cut for showing, its full redacted output is saved in the task's
  temporary folder and named in the result with how to read parts of it through `run_command`. `read_file` cuts at whole lines and says which lines it showed
  and how to go on; one too-long line says how to read part of it. `edit_file` and `patch` first match the
  exact text, then forgive trailing spaces, curly quotes, dashes, special spaces and CRLF line endings, keeping
  untouched lines byte for byte; `changes` may be one object, a list, or JSON text. Summaries append the exact
  files read and changed from the tool calls. A plan or billing limit is not retried and keeps the provider's
  own words.
- When tests fail, for whatever reason, the builder is shown the command and its output, whichever program runs
  it (built in, OpenCode, Codex or Pi). It fixes the change, hands in a better `test_command`, or names a
  `computer_problem`. The built-in engine pauses the task on a `computer_problem`; Codex, OpenCode and Pi go on
  to Review with the tests unconfirmed for a person to decide. A changed command needs no approval: it shows in
  the task, and the reviewer sees it beside the approved one. Hades always runs the command itself, in its
  sandbox; an agent's word that tests pass does not count.
- Hades' own engine, OpenCode and Pi keep one conversation for each task, station and program in Hades' own data
  folder, outside the task's private folder that the command sandbox can write. Only your own user account can read
  these files, keys are removed before they are saved, and they never leave the computer. The same station continues
  its conversation after a pause and resume, failed tests sent back to Build, a refused hand-in, a lost connection
  or a restart of Hades, when the program, API service, address, model and teammate owning the station are
  unchanged. A new run of Review starts fresh; correcting a refused hand-in inside the same run continues. At the
  start of a continued run it is told it worked on this before in the same conversation and gets the whole task
  opening as it stands now (including the reason it was sent back, the current goal and plan, messages from
  people, asked comments and any failed test output) without the system text; Hades' own engine sends the current
  system text and tools, and the outside programs also get their hand-in contract. Hades' own engine saves its
  conversation as it goes, one JSON line for each turn. Pictures are not kept and stand in the file as a short
  line saying they are gone. A tool call is written down before it runs; if Hades stops before its result is
  saved, the agent is told it was interrupted, may have taken effect and to check before doing it again, and the
  call is never run by itself again. Counters for repeated failures and idle calls start at zero in a continued
  run; the per-task token limit stays as it is. Inside one run, a refused hand-in gets only the refusal and the
  contract, and a retry after a lost connection gets only the go-on line, new messages from people and the
  contract. A changed model, program, API service, address or teammate, a missing or damaged conversation, a
  provider's refusal of the saved turns as invalid, or **Begin again** on a paused task starts fresh once with the
  full instructions. A passing error is retried up to three times while the same conversation goes on; a used-up
  plan, a refused login or an unknown model is not retried, and without a conversation Hades retries only if no
  files changed. Kept conversations are deleted when the task is merged, cancelled or deleted, and when Start
  fresh deletes the tasks.
- When the same tests fail twice with the same output (times, process numbers and hashes aside), the built-in
  engine pauses the task instead of using another round, while Codex, OpenCode and Pi go on to Review with the
  tests unconfirmed. A test command that is not there in the sandbox, or a test time limit or sandbox failure,
  also leaves the tests unconfirmed for those programs. A paused task offers **Change test command**: it
  saves the new command and resumes. When the diff holds only content files, it first suggests a `test -s` check
  of those files. Changing the command after failed tests runs them again on the existing commit at Test.
- `look_at_page` is offered only when the app is running, starting or has a saved run command. A failed look tells
  the agent not to retry it, and the review prompts say to judge the change itself when no page can be opened.
- A commit that changes only Markdown or documentation files skips the designer even if the spec had a visual
  criterion. The reviewer alone approves the change.
