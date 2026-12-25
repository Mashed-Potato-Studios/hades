# Hades: an AI team

Date: 2026-12-24. Status: approved on 2026-12-24. Step 1 is being built since 2026-12-25. Built after `2026-12-24-hades-web-preview-design.md`.

Whoever sets up Hades is the senior lead of a small team. Five AI teammates do the work, and the lead decides.
It should feel like a team at work, and everything it shows must be true.

## 1. The team

| Teammate | Works at | Does |
|---|---|---|
| Planner | Spec, Plan | Writes the spec, splits a goal into tasks, says who does what |
| Senior developer, front end | Build | Screens and what people touch |
| Senior developer, back end | Build | Data, rules and servers |
| Designer | Build, Review | Makes and checks what is visible, using Preview |
| Tester and reviewer | Review | Checks tests, faults and size of the change |
| **You, the senior lead** | Spec, Merge | Approve, reject, reassign, take over |

- The team is there from the start. There is nothing to put together. Each teammate has a name, a face, a job,
  written instructions and a model. The lead can change all of them, except the job.
- At first the planner, both developers and the reviewer use the models chosen for the three agents of today.
  The designer uses the builder's.
- The safety rules stay: no agent approves its own work, and only a person approves Spec and Merge.
- A change with visual criteria needs the designer's approval as well as the reviewer's. When the designer built
  it, the reviewer alone approves, and also looks at the pictures.

## 2. Working at the same time

- The planner names a teammate for each task. The lead can choose another.
- A teammate works on one task at a time. Within one task, one teammate works at a time, so two never edit the
  same file. Different tasks run side by side, each in its own copy of the project, also across projects.
- At most two tasks run at once at first. The lead can set one to five.
- Merges happen one after another. A task whose base has moved is brought up to date and tested again.
- A daily token limit covers the whole team. At the limit nothing new starts, and Hades says so. Work that has
  begun, and every part of an approved goal, is finished. (Changed on 2026-12-25; before, everyone paused.)

## 3. Giving the team a goal

- **New task** also takes a goal, such as "add accounts". The planner answers with a list of tasks, their order
  and who does each. Nothing starts before the lead approves the list.
- After that, a free teammate picks up the next task that waits for nothing. Every task still has its own Spec
  and Merge approval. The lead may approve all specs of one goal together. Merge is always one by one.
- Tasks that start by themselves, on a schedule or after a failing test, get their own design later.

## 4. Faces

- Each teammate has a portrait that looks like a photo. The people do not exist. An image model makes the
  portraits once, and they come with Hades, so nobody's photo is used and a user pays nothing for them.
- The lead sees the candidates before any goes in. Hades comes with twelve, so a face can be swapped.
- An AI teammate always has a small **AI** mark on the portrait and in its name for screen readers. Real people
  will join teams later, and nobody may take one for the other. The person's own picture has no mark.

## 5. Movement

A portrait stands where its owner is working, and glides when that changes. It shows at four places:

| Place | Moves when |
|---|---|
| The line of a task | The task goes to another station |
| Task list and project tab | A teammate starts or leaves a task |
| Spec, Files and Change | A teammate reads or edits that criterion or file |
| Browser | A teammate looks at the page |

- Every move comes from something in the log. Waiting looks like waiting. Hades never plays busy.
- The person has a portrait too, at the task and file they have open, so both are seen working side by side.
- A press on a portrait shows what that teammate is doing and offers a message to them.
- With Reduce Motion, portraits change place without gliding. A window that stands still costs no more processor
  time than today (limit 5% of a core).

## 6. Order of work

1. The five teammates with names, jobs, models and portraits. Still one task at a time.
2. Movement in all four places.
3. Several tasks at once, with the daily limit.
4. Goals.

Each step works by itself and is merged by itself.

## 7. How it is checked

- Old tasks and settings still load, with the agents of today shown as the matching teammates.
- Two tasks run at once with a stand-in model, one fails, and the other goes on.
- Each move on screen is matched to an entry in the log.
- One real goal of three small tasks goes to Merge, with its token use written down.
