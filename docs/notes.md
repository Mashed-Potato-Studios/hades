# Developer Notebook

Developer Notebook is the shared diary inside Hades for the person and their AI teammates. Every
entry belongs to one project, and the day's entries are grouped by project. Work done by a task
files its planning notes under that task's project and names the task it came from.

Open the whole notebook with **Notebook** in the top bar, or the notebook button beside **Settings**
in the task list. Choose a project on the left to see only that project's diary and to write a note
for it. The **Notebook** tool in a task's dock shows the same diary filtered to the open task's
project and attaches the task when a note is written there.

## What goes in it

- When the planner hands in a **Spec**, **Plan** or a goal's **Parts**, Hades adds a Markdown entry
  with the goal and criteria, the numbered steps, or the parts, under the task's project.
- Every AI teammate can read the whole notebook across every project with `read_notebook`, and can
  add a note in their own voice with `write_notebook`. Their note is filed under their task's
  project, signed with their name and face, and may be seen by the person and every teammate.
- The person writes Markdown notes under a project with **Write a note**. **Preview** renders the
  Markdown with the same reader Files uses; **Edit** returns to the multiline text field.

Notes are stored in the `notebook` table of `hades.db` in Hades' data folder, never in a worktree,
Git history or pull request. They stay on this computer, and are sent to the model provider only
when a teammate reads the notebook. Keys are removed from teammate-written notes before they are
saved.
