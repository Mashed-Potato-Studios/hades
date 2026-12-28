# Developer Notes in Hades' own style

- **Date:** 2026-12-28
- **Status:** proposed; waiting for the person's approval. Nothing here is built yet.
- **Supersedes:** the reverted leather-bound notebook from `c179b6e`. That screen used leather, cream paper,
  stitching, ruled lines and a red ribbon, which do not belong to Hades' look.

## 1. Purpose

Every developer keeps a notebook of things that come up while working: what to try next, a decision and why,
a question, a snippet, a reminder for tomorrow. Developer Notes gives that notebook a home inside Hades.

It is one personal notebook for the person using Hades. It is not attached to a project, a worktree, a task or
an agent, and it is not seen by any of them. The physical-notebook idea stays in how it behaves: numbered pages,
a subject and date on each page, bookmarks, and a place to write at length. The look is Hades' own look.

## 2. Where it lives

- The sidebar keeps its place. A new icon button sits beside the Settings gear, in the same row as **New task**.
  It uses the same 32x32 quiet button as Settings, with the tooltip and screen-reader name **Developer Notes**.
- Pressing it opens **Developer Notes** in the main area, where Settings and New task open. The project tabs,
  task list, bottom line and window chrome stay as they are. The screen works whether or not a project is open.
- Leaving the screen saves any pending edits. The notebook stays in the Hades data folder on this computer.

## 3. The look

Developer Notes is built from the same parts as Settings and New task. It does not bring its own colours,
textures or shadows.

- **Ground and surfaces:** black ground, `raised()` for the selected page row and hover states, `edge()` for
  1px borders. No gradients, paper colours, leather, stitching, shadows or decorative canvas drawing.
- **Text:** headings use `title_ink` (the screen title is 28 pt); labels use 12 pt medium muted text; writing
  uses the regular body face. The subject is the only larger field, 17 pt semibold, as a page heading should
  read clearly above its text.
- **Red:** stays what it already means in Hades: the one main action, the current station, and what is
  dangerous or needs the person. A bookmark is not red; it is an icon and a word in the page list. The
  delete-page action is the existing `Danger` action.
- **Controls:** buttons are `action()` in its existing tones; fields use the existing entry/editor styling:
  black fill, 1 px `edge()` border, 7 pt corners, white caret and text, muted label above the field. The body
  editor uses the existing multiline text field rather than a paper-styled editor, with selection in a quiet
  grey tint and comfortable line spacing.
- **No skeuomorphism:** no page turning animation, no faux ruled lines, no ribbon, no cover, no spine, no
  printed masthead. The notebook is suggested by numbered pages, subject/date fields and bookmarks.

## 4. Layout

At the window's normal 1360 x 860 and its smallest 1080 x 700, the main area holds two columns with the
standard 28 pt page padding:

```
Developer Notes                                    [ New page ]
Yours alone. Not shared with projects, tasks or agents.        Saved

Pages                    +---------------------------------------------+
1  Untitled           ☆  | SUBJECT                                     |
   Dec 28                | [ Fixing the loop guard                     ] |
2  What I tried       ★  |                                             |
   Dec 27                | DATE                                        |
3  Tomorrow              | [ 28 December 2026                         ] |
   Dec 26                |                                             |
                         | [                                           |
                         |   Write here...                             |
                         |                                             |
                         |                                             |
                         |                                             |
                         | ]                                           |
                         |                                             |
                         | [ Bookmark ]  [ Delete page ]               |
                         +---------------------------------------------+
```

- **Page list** on the left, 220 pt wide, scrolls when there are many pages. Each row is a selectable item like
  a task in the sidebar: page number, subject (or **Untitled** in muted text), date (or **No date**), and a
  bookmark icon when marked. The open page has a `raised()` background and white text. A press selects it.
- **Editor** fills the rest. Subject and date are single-line fields with labels above them. The body is a
  large multiline field that fills the remaining height and scrolls inside itself. It keeps line breaks and
  plain text as typed; it is not a Markdown preview or a rich-text editor.
- **Header:** the screen title and the one-line privacy note are on the left; **New page** is on the right.
  A quiet save state (**Saved** / **Saving…**) sits near the header and never blinks.
- **Page actions:** below the body editor, **Bookmark** / **Remove bookmark** and **Delete page**. The last
  page cannot be deleted. Deleting a page that has any subject, date or writing asks first in the same dialog
  style as other work that would be lost; an empty page is removed at once.
- With the sidebar folded, the main area simply gets wider. At the smallest window the page list stays 200 pt
  and the editor keeps at least 480 pt; nothing folds or opens a menu.

## 5. How pages work

- A fresh notebook has one empty page. A new page gets today's date, becomes the open page and is added at the
  end of the list. The notebook holds 1 to 32 pages; at 32 pages **New page** says why it cannot add another.
- Subject is one line, at most 200 bytes; date is one line, at most 80 bytes; line breaks in either become
  spaces. Body text keeps all whitespace and lines. The body has no separate formatting toolbar.
- A page with writing and no date gets today's date when it is first written on. Any page's date can be
  edited by hand, so an old entry can carry its real date.
- **Bookmark** toggles the page's mark. The icon appears in the list, the button's word changes, and the
  screen reader says **Bookmarked**. It has no colour of its own.
- **Next** and **Previous** are not separate buttons; the page list is the navigation. A click on another page
  first syncs the body field to the current page, then loads the chosen page's body.
- Text editing keeps full keyboard behaviour through the existing field widget: selection, copy, paste, undo,
  redo, scrolling and the normal caret. There is no autocomplete, spell-checker change or formatting command.

## 6. Saving and privacy

- Changes save after a short pause (about 400 ms) and immediately when leaving Developer Notes or closing the
  window. The save state is quiet and honest: **Saving…** while pending, **Saved** once written.
- The notebook is stored with the app's own local state in `workspaces.json` under its `notes` field, so it
  survives restarts and updates with the rest of Hades' settings. It is not written into any project folder,
  worktree, Git repository, task log or event stream.
- Agents cannot read it: it is not a tool, skill, rule or task field, and it is never added to a model request.
  No key, token or network request is involved. It is not sent to GitHub or any server.
- The notebook is per installation, not per project and not synced between computers. A corrupt or missing
  `notes` value falls back to one empty page and does not stop Hades from opening.

## 7. What is not included

Rich text, Markdown rendering, images or attachments, folders or tags, search, export or import, sharing,
sync between computers, project-specific notes, agent access, reminders and a menu-bar quick note. Each would
need its own thought; none is needed for the notebook to be useful.

## 8. How it will be built

- `pkg/app/notes_state.blood`: `NotePage` and `Notebook` models, page selection/add/remove, subject/date/body
  edits, bookmark, the 32-page and field limits, today's date, dirty flag, debounce ticks, flush and the
  bridge to the existing multiline field. No new font, colour or canvas helper.
- `pkg/app/notes_view.blood`: the Hades-styled screen described above using `look.blood` tokens and the
  existing button, field and list patterns. No custom paper/leather painting.
- Wiring in `types.blood` (`Screen.Notes`, `Workspaces.notes`, note state/messages/commands), `update.blood`,
  `panels.blood`, `workspaces.blood`, `desk.blood`, `view.blood`, `tasks_view.blood` and `words_places.blood`.
  The existing multiline text widget is reused; the temporary `WordsPaper` editor from the reverted commit is
  not brought back.
- Tests in `notes_tests.blood` for page rules, editing, switching pages, autosave/flush, persistence,
  privacy (not in tasks/events), page limits and layout fit; `gallery_notes.blood` for rendered pictures at
  large and small window sizes; updated screen/click tests for the sidebar button and screen navigation.
- `docs/notes.md` explains the feature in the same voice as the rest of `docs/`.

## 9. Done when

- A person presses the sidebar button, writes on several pages, bookmarks one, edits a date, deletes an empty
  page and deletes a written page only after confirming.
- The notebook is still there after quitting and reopening Hades, and leaving the screen mid-edit does not
  lose the last keystrokes.
- Agents and tasks never see the notebook, and no note text appears in `hades.db`, task logs, Git or network
  traffic.
- Pictures at 1360 x 860 and 1080 x 700 look like the rest of Hades: black ground, grey borders, white text,
  red only where Hades already uses it, no paper or leather imagery. All app and engine tests pass.
