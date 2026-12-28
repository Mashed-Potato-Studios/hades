# Project rules and skills

Hades gives every agent the project's own guidance from the commit the task began at. A task cannot change the
guidance it is given by editing its worktree.

## Rules

- The root `AGENTS.md` is used, or `CLAUDE.md` when there is no `AGENTS.md`.
- When an agent reads or edits a file in a subfolder, Hades also loads that folder's nearest `AGENTS.md` (or
  `CLAUDE.md`) and the rules of the folders above it, up to the project root. Each folder is read once in a session.
- Rules come from the base commit, like the root rules. A pull request from outside the team reads rules from the
  branch it goes into, not from the pull request.
- Rules are project guidance, not permissions. They cannot change a station, an agent's tools, a task's permissions,
  the sandbox, or how work is handed in.

## Skills

A skill holds reusable instructions for one kind of task, with optional supporting files beside it.

```text
.hades/skills/
├── git-release/
│   ├── SKILL.md
│   ├── references/release-policy.md
│   └── scripts/changelog.sh
└── review.md
```

`SKILL.md` (or a flat `<id>.md` at the skill root) starts with optional frontmatter:

```markdown
---
name: Git Release
description: Prepare release notes, version bumps and GitHub releases
---

## Workflow

1. Read `references/release-policy.md`.
2. Summarize merged changes since the previous tag.
```

- `name` is the display name. It defaults to the skill's ID.
- `description` is shown to the model. Skills without a description are not listed automatically.
- `disable-model-invocation: true` hides a skill from the automatic list. It can still be loaded by ID.
- The skill ID comes from the path: `git-release/SKILL.md` and `git-release.md` both have the ID `git-release`.
- A folder with `SKILL.md` is one skill. Supporting files up to ten are named when it loads; paths inside the skill
  are relative to the folder holding `SKILL.md`.
- Hades also reads compatible skills from `.agents/skills`, `.opencode/skills` and `.claude/skills`. Later sources
  win: `.claude`, then `.agents`, then `.opencode`, then `.hades`.
- Skills are read from the task's base commit, like rules, so a task cannot rewrite its own skills.

An agent sees only each listed skill's ID, name and description. When a skill fits the work it calls `load_skill` with
the ID, and the skill's instructions are added to that conversation. Helpers can use the project's rules and skills
too. Loading a skill costs tokens for its text, not for every skill in the project.
