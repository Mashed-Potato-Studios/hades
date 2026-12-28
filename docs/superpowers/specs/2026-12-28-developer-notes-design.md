# Developer Notebook in Hades' own style

- **Date:** 2026-12-28
- **Status:** implemented in 0.1.18.
- **Supersedes:** the private, plain-text notebook proposed in the earlier version of this file and the
  reverted leather-bound notebook from `c179b6e`.

## 1. Purpose

Hades keeps one shared developer notebook for the person and their AI teammates. It is a diary of
what was planned, decided and thought about throughout the day, across every project the person
works on. A solo developer gets teammates who write down their thoughts and questions and read
what the person and the other teammates wrote.

The notebook is not a task log and it is not owned by a task. Every entry belongs to a **project**.
Work done by a task files its entries under that task's project and names the task it came from.
The person's own notes also belong to a project; there are no general notes without a project.

## 2. Where it lives

- **Notebook screen:** an icon button beside Settings in the task list opens **Notebook** in the
  main area, like Settings and New task. The left side lists **All projects** and each known
  project; the right side is the diary, grouped by day with each project's entries together.
- **Notebook tool in a task:** the task dock has a **Notebook** tool next to History. It shows the
  same diary filtered to the open task's project. Writing a note there files it under that project
  and attaches the open task.
- The screen works with or without a project open. Leaving it keeps any draft note until it is
  added or cancelled.

## 3. The look

The notebook is built from Hades' own parts, in both the dark and light themes:

- black/white ground, `side()` cards, 1 px `edge()` borders and 7-10 pt corners;
- headings in the title face, labels in muted medium text, writing in the body face;
- `blood()` red only for the one main action;
- no leather, paper, ruled lines, stitching, ribbons or other skeuomorphism.

Each entry is a quiet card with the author's portrait, their name and role, the time, a small kind
badge (**Spec**, **Plan**, **Parts** or **Note**) and the task it came from when it has one. Pressing
the task opens that task. Markdown is rendered with the existing Files Markdown reader.

## 4. What goes in

### Automatic planning entries

When the line records a planner's structured result, Hades also adds a Markdown entry under the
task's project, signed by whoever submitted it and naming the task:

- **Spec:** goal, numbered acceptance criteria and test command.
- **Plan:** numbered steps with files and the criteria each meets.
- **Parts:** each part's title, brief, builder and earlier parts it waits for.

The automatic entry is written at the same time as the log event (`record` in the engine) so every
path — an agent's `submit`/`split` and a person's form — records it. Other events do not create
entries automatically.

### Teammate notes

Every station agent has two tools:

- `read_notebook` reads the **whole notebook across every project**, with optional `project`,
  `limit` and `before` filters. The answer is oldest first, keeps the newest entries that fit, and
  says when older entries were left out.
- `write_notebook` adds a Markdown note under the caller's task project and task, signed with the
  caller's teammate identity. Notes are at most 6,000 bytes, secrets are redacted, and the tool
  returns the new entry ID.

The common agent instructions tell teammates to read the notebook at the start of each station and
to write when they have something worth saying in their own voice: a decision and why, an opinion,
something they noticed, or a question for the person. They never wait for an answer.

### The person's notes

A person can write a Markdown note under any project:

- on the Notebook screen, choose a project first, then **Write a note**;
- in a task's Notebook tool, the open task's project is already chosen and the task is attached.

The composer uses the existing multiline editor with **Preview** / **Edit** and **Add note** /
**Cancel**. Added notes are immediate and visible to every teammate on that task's next read.
Notes cannot be added without a project. This first version has no editing or deleting of already
added entries.

## 5. Markdown

Notes, teammate notes and automatic entries are Markdown. The composer reuses the existing
multiline field; previews and entries reuse the Markdown reader and layout used by Files. No new
rich-text engine or formatting toolbar is added.

## 6. Storage and privacy

- Entries are stored in a `notebook` table in Hades' own `hades.db` in the data folder, not in any
  worktree, Git repository, diff or pull request. Starting fresh with tasks removes them with the
  database.
- Columns keep the local day and time (`day`, `hm`) snapshotted when written, the project path,
  optional task ID and title, author actor kind and ID, kind and Markdown body.
- The notebook is local to this computer and is not sent to GitHub or synced. It is shared with
  the task's agents: when a teammate reads the notebook, its text goes to the configured model
  provider. Keys are removed from teammate-written notes before they are stored.
- The window loads the notebook from the desk thread as news; the desk sends the full list again
  only when the entry count or highest ID changes.

## 7. How it is built

- `pkg/engine/notebook.blood`: `Note`, local day/time stamp, `add`, `list`, automatic Markdown for
  Spec/Plan/Parts, agent read/write formatting, tool schemas and `actor_words`.
- `pkg/engine/store.blood`: `notebook` table and index in the store schema.
- `pkg/engine/flow.blood`: `record` adds automatic entries after a successful append.
- `pkg/engine/prompts.blood`, `session.blood`, `permissions.blood`: notebook instructions, the two
  tools for station agents, handling and permission actions.
- `pkg/app/notebook_state.blood`: notebook state, day/project grouping, project list, draft
  composer, note limit and add command.
- `pkg/app/notebook_view.blood`: Notebook screen, task Notebook tool, entry cards and composer.
- Wiring in `pkg/panels/types.blood`, `pkg/app/types.blood`, `update.blood`, `view.blood`,
  `panels_view.blood`, `panels_over.blood`, `dock_view.blood`, `desk.blood`, `main.blood`,
  `tasks_view.blood`, `words_field.blood`, `words_places.blood`, `md_view.blood` and
  `workspaces.blood`.
- Tests in `pkg/engine/notebook_tests.blood` and `pkg/app/notebook_tests.blood`, plus updated
  panel, task-pane, icon and screen tests for the new tool and sidebar button.
- `docs/notes.md` describes the feature for readers of the docs.

## 8. Done when

- The sidebar opens Notebook; All projects shows days with project-separated entries; choosing a
  project shows only that project and lets the person write a Markdown note with preview.
- A task's Notebook tool shows that task's project across tasks, writes under that project with the
  task attached, and links entries back to tasks.
- Recording Spec, Plan and Parts adds readable Markdown entries under the task's project; agents
  read the entire notebook and write notes under their task's project with their own name.
- Notes never appear in a worktree, Git diff or pull request; keys in teammate notes are redacted.
- The engine, app and panel suites pass and the app builds for Linux.
