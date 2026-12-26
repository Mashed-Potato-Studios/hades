# Starting out: projects and the first start

- **Date:** 2026-12-26
- **Status:** design approved by the person on 2026-12-26; this text waits for their review
- **Part 1 of 3** before the pre-release. Part 2 is GitHub, part 3 more pages on the website.
- **Works when** a person with an empty computer gets from the first window to a running task without leaving Hades, and anybody can go through the first start again as often as they like without touching their real keys.

## 1. Decided with the person

| Question | Answer |
|---|---|
| New projects | Hades can create one. It does not need GitHub |
| Folder without Git | Hades offers to start Git instead of refusing |
| Where the choices are | The last setup step and the **+** at the top, with the same words |
| First start again | **Set up again** and **Start fresh** in Settings |
| Testing the first start | A Hades opened with a test folder has keys of its own |

The approved words and order: **Create a project**, **Open a folder**, **Copy one from the internet**. Setup's heading becomes "What are you working on?". **New task** and its **Choose folder** stay as they are, and also offer to start Git.

## 2. Create a project

- Two fields: **Name**, and **Where**, which follows the name until the person changes it. "Tide shop" gives `tide-shop`: small letters, digits and dashes, at most 64. A name that leaves nothing asks for another one.
- The place is the folder used last time, at first `Projects` in the home folder. Hades makes it if it is missing.
- An existing folder is fine when it is empty. When it holds anything, Hades says: "That folder already has files in it. Choose another name, or open it instead." **Open it instead** goes on with section 3.
- Hades makes `README.md` with the name, `.gitignore` with the list of section 3, starts Git with the branch `main`, and makes the first commit "Start NAME" with the person's own Git name, or with Hades' where there is none, as today.
- If a step fails, what Hades made is taken away again, and only that. The sentence names the folder and the reason.
- Then the project is on show with **New task**, whose hint reads "For example: a page that shows today's tides".
- On a computer without Git, Hades says so before anything else, with the way to get it: on the Mac Apple's own installer window, on Linux one line for the system's packages.

## 3. Open a folder

- With Git and a commit: as today.
- **Without Git,** or with Git and no commit: "Start Git in NAME?" with the number and size of the files the first commit would hold and what is left out. **Show the files** lists them, largest first. **Start Git here**, **Choose another folder**.
- Hades writes a `.gitignore` only when there is none. The list is short and one constant in the code: installed packages (`node_modules`, `.venv`, `target`, `build`, `dist`), secrets (`.env`, `.env.*` but not `.env.example`, `*.pem`, `*.key`, `id_rsa*`, `id_ed25519*`), and system files (`.DS_Store`).
- When there is a `.gitignore`, it is not changed. Files on the list of secrets that it does not cover are shown in red, "These usually hold passwords", and are left out of the commit unless the person ticks them.
- One file over 50 MB, or more than 20,000 files, is said in the same window before the button works.
- No file is moved or changed. A folder of its own Git inside the folder is named, and left out.
- The home folder itself, `/`, and a folder inside another project are refused with the reason, as today.
- Counting runs beside the window, can be cancelled, and ends after 20 seconds with "This folder is very large. Choose a smaller one."

## 4. Copy one from the internet

- One field for the address, one for the place. `https://`, `ssh://` and `git@host:path` are taken, `owner/name` means GitHub. An address that holds a password is refused, because Git would save it in the project. Other forms, such as `ext::` or a path that begins with a dash, are refused.
- Git runs with the person's own settings for signing in, and never asks in a hidden place. When it is refused: "GitHub did not let Hades in. Check the address. If the project is private, sign in to GitHub first." Part 2 adds the sign-in and a list to choose from.
- It shows progress and can be cancelled. Until it is finished the copy lies beside its place under a name of its own, and is then renamed; after a cancel or a failure nothing stays.
- Submodules and hooks are not run. When the project has submodules, Hades says that they were left out.
- An empty project gets the offer of section 3.

## 5. Keys of a test folder

- Hades keeps its entries in the key storage under two names today: `hades`, and the account's `Hades sign-in`.
- Opened with the folder it always uses, nothing changes, so nobody has to connect anything again.
- Opened with any other folder, both names get an ending made from that folder's real path: `hades test 3f9a1c2b7d10`. The ending is added in one place around the key storage itself, so no part of Hades can forget it. Nothing falls back to the real entries.
- The top of the window shows "Test folder" beside the tabs, so nobody mistakes one for the other.
- **Remove test keys** in About of such a window deletes its entries. They cannot be found by hand easily, so closing the window offers it once.

## 6. Set up again, and Start fresh

Both are in Settings, in a part of its own called **Start over**.

- **Set up again** shows the three steps once more with today's answers filled in. Each step can be kept with **Continue**. Nothing is deleted, no task is stopped, and it can be left at any time.
- **Start fresh** removes the settings, the list of open projects and all of Hades' entries in the key storage, and ends the sign-in at OpenAI as **Sign out** does. Projects on the computer are not touched.
- It waits until no agent works. Tasks with work that is not merged are listed by name. The person chooses **Keep the tasks**, which is marked, or **Delete them too**.
- The window says what goes and what stays before the red button. If one entry cannot be removed, Hades names it and removes nothing else after it.

## 7. Parts

| Part | Does | Knows nothing of |
|---|---|---|
| `hades.engine`, `new_project.blood` | Makes a project, looks at a folder, starts Git, copies from an address | Windows and settings |
| `hades.core`, plain functions | Folder name from a project's name, checks of an address, what is left out | Files and Git |
| `hades.app`, start screens | The three choices, the forms, the offer | How Git is run |
| A layer around the key storage | Adds the ending of a test folder to every name | What is stored |

All Git runs through `hades.engine.git`, so hooks stay off. Copying is the first command that uses the network and gets a time limit of 30 minutes.

## 8. Tests

- Plain functions: names with accents, dots, emoji and nothing left; every form of an address, good and bad; the lists of what is left out.
- With real Git in a temporary folder: each path of sections 2 to 4, each step failing once, cancel in the middle, a full disk, a folder that cannot be written, a name with spaces, a link that leads elsewhere, a copy from a repository on the same computer.
- Keys: a test folder reads, writes and deletes only its own names; the usual folder uses the names of today, letter for letter.
- **Start fresh** with an agent at work, with unmerged work, and with a key storage that refuses.
- By hand with a real pointer, on the Mac and on Omarchy: the whole first start from nothing, once for each of the three choices. Then the person does it once.

## 9. Order

1. Names in the key storage for test folders, so that everything after it can be tried from zero.
2. Create a project, and the three choices in setup and behind **+**.
3. A folder without Git.
4. Copy from an address.
5. **Set up again** and **Start fresh**.

**Not in this part:** ready-made kinds of projects, putting a new project on GitHub (part 2), more than one Git program, projects on another computer.
