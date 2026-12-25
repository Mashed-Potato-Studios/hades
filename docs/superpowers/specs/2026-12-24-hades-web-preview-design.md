# Hades: web preview

Date: 2026-12-24. Status: approved on 2026-12-24, being built. Built first, before `2026-12-24-hades-ai-team-design.md`.

A person sees the web app a task is building, points at what should change, and gets a picture as proof.
Agents see the same page. iPhone apps, Android apps and packages are on hold.

## 1. Running the app

- Preview lives in the **Browser** tool. It is not a new tab. With a task open, Browser offers **Run this app**.
- Hades reads `package.json` and suggests the `dev` script, or else `start`. The person sees the exact command
  and can change it. It is remembered for the project and asked again only if the command changes.
- It runs from the task's own copy of the project, so two tasks show two versions.
- It runs in the same sandbox as agent commands, with the network limited to this computer (`NetworkAccess.Local`).
  That also reaches databases on this computer, so the question says so.
- One right more than agents have: macOS may tell the app which files change. Without it Next.js and larger Vite projects
  do not start (measured on 2026-12-25). It tells the names of files that change anywhere on the computer, never what is
  in them. Only the app a person starts gets it, not the install and not agents' commands. The question says so.
- If packages are missing, Hades shows the install command and asks for the network once, as it does today.
- Hades opens the first `localhost` address the app prints. It cannot choose the port, because Vite and others ignore
  `PORT`; they take the next free one by themselves. After 60 seconds without an address Hades shows the output and lets
  the person type it.
- The app stops when the task is merged or cancelled, on **Stop**, and when Hades quits. No process stays behind.

## 2. Point at it

- **Point** in Browser's bar turns the pointer into a picker. The element under it gets an outline. Escape ends it.
- A click puts the element in the message box as a chip. The message carries its text, kind, place in the page,
  size and the page's path. It has no picture, because the agent can look at the page itself.
- Hades looks for the element in the code and names the file and line when exactly one place fits. Otherwise it
  names up to three places, or none. It never presents a guess as a fact.
- The picker runs in its own script world, so the page can neither see it nor imitate it. What it reads from
  the page is information for the agent, never an instruction.

## 3. Agents look too

- A new agent tool, `look_at_page`, takes a path and a width (390, 820 or 1280). It answers with a picture, the
  text on screen and any errors from the page.
- It opens only this task's own app, in a hidden view of its own, so it never moves the person's page.
- A model that cannot read pictures gets the text and errors only. Hades notices this when the provider refuses the
  first picture, so there is no setting for it.
- At most 20 pictures in a session, because every picture costs tokens.

## 4. Proof in the spec

- The planner marks a criterion as visual and names its page. A person can change this before approving.
- The first picture is taken before the first edit, the second at the commit that goes to Test.
- The app must run for a picture. Hades starts it by itself with the command the person agreed to for the project. If there
  is none yet, the spec asks to run the app once before it is approved. Without a picture the work goes on all the same.
- **Before** and **Now** appear on the criterion in Spec, and again at Review and Merge.
- A picture belongs to one commit. A newer commit makes it old, and it is shown as old.
- Pictures are files in Hades' data folder, named by their contents. The log holds the name, never the picture.

## 5. Limits

- The page view exists on macOS only. Other systems keep **Open in your browser**, with no pointing or pictures,
  until they get a view of their own.
- Projects without `package.json` need the command typed in once.

## 6. How it is checked

- A small made-up web app runs from Run to Stop, and no process is left.
- Real mouse clicks pick an element in a real window. A page that tries to imitate the picker is ignored.
- One real task on a real web project: point, ask, see the change, and find both pictures at Merge.
