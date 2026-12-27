# Permissions, and a better engine for agents

Status: approved on 2026-12-27, with "Work alone" merging on the person's computer without asking. Asked for on 2026-12-27: "developers prefer to set the level of permissions so that certain tasks are allowed", and an engine built with the best of what others learned.

## What was read

- Code Mode, https://anoma.ly/notes/codemode/: one `execute` tool runs a script that calls all other tools. Their numbers, over 113 tasks and three open models: the same pass rate, about 15% fewer steps and 18% fewer tokens.
- Pi, https://www.mariozechner.at/posts/2025-11-30-pi-coding-agent/ and its `docs/security.md` and `docs/compaction.md`: four tools, a very short prompt, project rules from `AGENTS.md`, long conversations made shorter by a summary. It asks nothing, and says that only real isolation protects, not questions.

Hades already has the isolation Pi asks for: every command of an agent runs in a sandbox that sees only the task's worktree, with no internet and no keys. So a level may answer Hades' questions. It never opens the sandbox.

## Part 1: Permissions

### The questions Hades asks today

1. Start building from this spec? (also: these parts of a goal)
2. May this one command use the internet?
3. Merge this into the base branch on this computer?
4. Everything at GitHub: send, answer, merge.

### Levels

A project has one level. A new task takes the project's level and can have another one.

| | Ask me (as today, the default) | Ask before merging | Work alone |
| :-- | :-- | :-- | :-- |
| Start from the spec | asks | goes on | goes on |
| A command that needs the internet | asks | known install commands go on, others ask | goes on |
| Merge on this computer | asks | asks | goes on when nothing below stands in the way |
| GitHub | asks | asks | asks |

Each of the first three can also be set by itself; the level then reads "Your own choice".

With a question about the internet, a third answer: **Always allow in this project**. It remembers that exact command. The list is in the project's permissions, where each can be removed.

### What still asks at every level

- Everything at GitHub (decided 2026-12-26: a person presses the last button).
- A task that holds words from people outside the team, such as a pull request from a stranger: all three questions.
- A merge that deletes or weakens existing tests, or changes files that run by themselves (automation, git hooks, install scripts).
- Three rejections by the review, the token limits, and a merge with conflicts a person has to decide.

### Rules

- Only a person changes a level: a new event `PermissionsSet { spec, network, merge }`, refused by `hades.core` from an agent or the engine. The engine may approve only what the task's own log allows. Old tasks have no such event and go on asking.
- The engine records its answer as its own, never as the person's: "Hades started building, as you allowed for this project."
- Lowering a level holds from the next question on. Work that has begun goes on.
- "Known install commands" is a fixed list (`npm ci`, `npm install`, `bun install`, `pnpm install`, `yarn install`, `cargo fetch`, `swift package resolve`, `uv sync`, `go mod download`, `blood pkg fetch`), matched as a whole command. Anything with `;`, `&`, `|`, `$`, a backtick, `<`, `>` or a line break asks.
- The setting says plainly what it means: a command with internet can send the project's code elsewhere, and packages run code of their own.
- In a team, a level belongs to the person who set it and holds for tasks they start.

### Where

- The project page: a line "Permissions" with the level. It opens a small panel with the three levels and the list of remembered commands.
- New task: the level, changed there for this task only.
- The question itself: "Allow once", "Always allow in this project", "Refuse".

## Part 2: The engine

In this order, each measured by turns and tokens per station:

1. **Project rules.** `AGENTS.md` at the root of the worktree, or `CLAUDE.md` when there is none, at most 32 KB, given to every agent. They come from the base commit, so a task cannot rewrite its own rules. They are the project's wishes and cannot change a permission, a station or the sandbox. For a task made from a pull request the base commit is the other person's own, so the rules come from the branch it goes into.
2. **Long conversations.** When a conversation nears what the model can hold, the older part becomes a summary: the goal, what is decided, files read and changed, what is left. The newest part stays as it is. This happens from 150,000 tokens on, and at once when a smaller model says that it is full. The log keeps everything.
3. **Fewer turns.** Several changes to a file in one `edit_file`, and a prompt that asks for reads together.
4. **Code Mode: not now.** Its gain comes from many tools and long chains of calls. Hades gives an agent five or six tools, and `run_command` already runs a script in the sandbox. Their script engine is written in Rust and would be a foreign part inside a Blood app. It becomes worth it when Hades lets agents use outside tools; the catalog with `search` is then the part to take first.

## Builds

GitHub does not build Linux: the organization's limits do not allow it. Linux is built on the user's desktop over SSH, with the same version number as the Mac's, before `release add`.
