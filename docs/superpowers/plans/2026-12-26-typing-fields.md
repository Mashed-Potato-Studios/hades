# Fields with several lines take real letters

> Found on 2026-12-26 in the first pull request on the real GitHub: a click into "Answer", "Your words for the team" or the description, then typing, changed nothing. Words for the team were sent empty.

**Goal:** every field with several lines in Hades can be typed in, on Mac and Linux: the answer on a pull request, the words for the team, the description of a pull request, the answers in Update pull request, and Edit in Files.

**Cause:** `ui.View.editor_in` and `ui.SharedDocument` only draw. In toolkit 0.0.21 nobody hands them typed letters: `ui.app.Runner` does not, and the only way to change the document is `ui.Scene.edit_document`, which needs the scene that the runner keeps to itself. The tests put the text in by command, so they never saw it.

## Global Constraints

- One field of our own, used in all five places. `ui.SharedDocument`, `ui.View.editor_in` and `editor_in_styled` are gone from `pkg/app` afterwards.
- The text lives in `ui.doc.Document` (it is public, and has `apply` with Replace, Undo and Redo). Do not write another undo.
- Tests click into the field with `.Move`, `.Down`, `.Up` and type with `ui.Input.Commit` and `ui.Input.Key` through `ui.Scene.input_with`. No test may put the text in by command to prove that typing works. Existing tests that need a text in a field may still use the message.
- What a person typed is never lost: not by a redraw, news from GitHub, another task opened and back, or a file that changed on disk. The rules that exist for this stay.
- Same look and same behaviour on Mac and Linux. No system words on lines that hold for every system.

## Task 1: The field itself

**Files:** create `pkg/app/words_field.blood` (state and rules, no drawing), `pkg/app/words_field_view.blood`, `pkg/app/words_field_tests.blood`.

- [x] State: the document, the selection (anchor and caret, bytes on whole letters), text being composed, and a number that grows with each change. Give `FilesDoc` this inside, and keep its name and `FilesState.doc_text`, so that few callers change.
- [x] Drawing: wrapped lines at the real width with `measure_text`, the selection behind the text, a caret while the field has the focus, a grey hint (`muted()`) while it is empty. Colours come from the existing functions.
- [x] Input through `v.on_input`, as `terminal_view.blood` does it. The closure knows the lines that were drawn, so it turns a click, a drag, Up and Down into byte places. A message with places carries the change number that it was made for, and an old one is dropped. Letters, Backspace and Delete need no places: they act on the selection as it is when they arrive, so fast typing loses nothing.
- [x] Keys: letters, Enter (new line), Backspace, Delete, arrows, Home, End, with Shift for selecting; by word and to the ends with the keys usual on Mac (Option, Command) and Linux (Ctrl); select all, copy, cut, paste, undo, redo. Double click selects a word. Tab leaves the field, and Shift-Tab goes back. Escape and shortcuts of the window (Save with Command-S, or Ctrl-S on Linux) still reach the window. Copy and paste use the clipboard way that the app already has; look at how the Terminal and the single-line fields do it.
- [x] Composed text (accents, Japanese) shows at the caret, underlined, and goes in when it is finished.
- [x] The place of the caret stays in sight: a field with a highest height scrolls inside.
- [x] The field says its name and its text to a screen reader, and `cmds.focus(id)` puts the cursor in, as before (`pull_field_id`).
- [x] Tests for each point, among them: 200 letters in one go without a redraw between them; a letter of several bytes and a joined emoji deleted by one Backspace; a click at the end of a wrapped line; an old place after a change is dropped; CRLF pasted becomes plain lines.

Commit: `feat: a field with several lines that takes real letters`

## Task 2: The five places

**Files:** `pull_forms.blood`, `pull_forms_view.blood`, `send_state.blood`, `send_view.blood`, `send_back*.blood`, `update_state.blood`, `update_view.blood`, `files_state.blood`, `files_update.blood`, `files_view.blood`, `files_gallery.blood`, the message type, their tests.

- [x] Hints: "Write an answer", "Your words for the team", "Description", "Answer to NAME".
- [x] One test per place that opens the real screen, clicks into the field, types, and then checks what is sent or saved: the answer's text, `text` in `SentBack`, the pull request's body, the answers in the update, the file's text in the Save job.
- [x] Edit in Files uses the typeface for code and does not wrap differently from reading. A file of 20,000 lines draws in under 16 ms and takes a letter in under 16 ms: only lines in sight are measured and drawn.
- [x] Undo in Files goes back to the text as it was opened, and then the file counts as unchanged.

Commit: `fix: answers, words for the team, descriptions and files can be typed in`

## Task 3: By hand (the main session)

- [ ] Real clicks and typing in all five places on Mac and on Omarchy.
  - Done 2026-12-26 on the Mac in the sample window: accents, Japanese, wrapping, new line, Backspace, arrows, Undo. Open: Omarchy, and copy and paste by hand.
- [ ] A second pull request on the practice project: an answer to a comment, words for the team that arrive, and "Keep fixing by itself".
