# How Hades looks and moves

The window is a factory line seen from above. One element is bold: the track of six stations at the top of a task. Everything else stays quiet so that the track, and whose move it is, can be read at a glance.

## Colour says whose move it is

Defined in `pkg/app/look.blood`. Never write a colour anywhere else.

| Name | Used for |
|---|---|
| `gold()` | The person's move: the one main button, "Waiting for you", a question |
| `sky()` | An agent at work |
| `moss()` | Passed, merged, added lines |
| `coral()` | Refused, failed, cancelled by mistake, removed lines |
| `side()`, `ground()`, `pane()`, `raised()` | Surfaces, darkest to lightest |
| `edge()` | Borders and empty track |
| `text()`, `muted()` | Words, and quieter words |

Colour never stands alone. The same fact is always in words too.

## Type

- `FACE_SIGN` (DIN Alternate) for titles and station names only, 15 pt and up.
- The system face for everything a person reads: 13 pt, 12 pt when quiet.
- `ui.FACE_MONO` for code, commands, file names in a diff and commit ids, 12 pt.
- Sentence case. No all-caps labels, no " · " between facts, no " — " inside labels, no arrows on buttons.

## Controls

- `action(...)` for every button. At most one `.Main` on a screen. `.Danger` only for what cannot be undone or refuses something.
- `entry(...)` for every field. Its name stays above it. `hint` is an example, never an instruction.
- A border is only for something a person can type in or a panel that floats. Group with space, not with boxes.
- Everything lines up on the left edge of its column.

## Motion

Motion answers a person or shows a change of state. Nothing moves only for decoration.

- The track: the marker glides when the station changes. A pulse runs ahead of it only while an agent works.
- What appears because something happened fades in and rises at most 10 pt (`animate`, `fade_enter`, `enter_dy`).
- A selection slides from the old item to the new one (`v.shared("...")` on one highlight).
- With Reduce Motion (`State.still`) nothing runs on its own. Never start a `Drift` when `s.still` is set.

## Always true

- Every control stays on screen at 1080 x 700 and at 1360 x 860, whatever the length of the content.
- Text from a model or a person is never cut without a way to read all of it.
- Every control says its name to a screen reader. Drawings are `v.decorative()`.
