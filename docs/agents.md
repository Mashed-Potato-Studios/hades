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
- A task pauses for a person when a tool fails in the same way 3 times; after 5 failed tool calls without
  progress (a file change in Build, or handing in work at Spec, Plan or Review); after 30 tool calls without a
  file change (20 after the first change, 50 in a read-only station); or after 150,000 tokens spent after the
  last file change without another change.
- When tests fail, for whatever reason, the builder is shown the command and its output, whichever program runs
  it (built in, OpenCode, Codex or Pi). It fixes the change, hands in a better `test_command`, or names a
  `computer_problem`, which pauses the task. A changed command needs no approval: it shows in the task, and the
  reviewer sees it beside the approved one. Hades always runs the command itself, in its sandbox; an agent's
  word that tests pass does not count.
- When the same tests fail twice with the same output (times, process numbers and hashes aside), the task pauses
  instead of using another round. A paused task offers **Change test command**: it
  saves the new command and resumes. When the diff holds only content files, it first suggests a `test -s` check
  of those files. Changing the command after failed tests runs them again on the existing commit at Test.
- `look_at_page` is offered only when the app is running, starting or has a saved run command. A failed look tells
  the agent not to retry it, and the review prompts say to judge the change itself when no page can be opened.
- A commit that changes only Markdown or documentation files skips the designer even if the spec had a visual
  criterion. The reviewer alone approves the change.
