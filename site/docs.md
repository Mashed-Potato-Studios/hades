# Documentation

Hades is a desktop app where you lead a small team of AI agents on a Git project. They plan a task, build it in their own copy, run your tests, review each other's work, and leave the merge to you.

New here? Get Hades from the [download page](/download/), then follow the steps below. The [Help page](/help/) has every install detail, troubleshooting note, and the answer to where your data lives.

## Start with a project and a task

1. **Connect a model.** Open **Settings**, choose a service, and give at least one model to your agents. You pay the model service directly. See the services below.
2. **Add a project.** Open a folder, copy one from GitHub, or create a new one. If it is not a Git repository yet, Hades can start it for you. Each task works in its own copy, so your files stay as they are until you merge.
3. **Describe the task.** Write what should change. Nadia, the planner, turns it into a spec with numbered criteria you can check and approve before any code is written.
4. **Let the line run.** The team moves the task through **Spec**, **Plan**, **Build**, **Test**, **Review** and **Merge**. You see every step in the line, and you can send a message or take over while it works.
5. **Read the change and merge.** You see every changed line and a warning if tests were edited. Nothing merges without you.

Open **Help** for the [first start walkthrough](/help/), installing [Git](/help/), and removing Hades.

## Six stations, one task

Each task moves through the same stations, and each station has a job:

- **Spec** — Nadia reads the project and writes down what finished means. You approve it before anyone writes code.
- **Plan** — Nadia splits the spec into steps. Every criterion must belong to a step, or the plan is not accepted.
- **Build** — Theo, Ines or Kofi works in the task's own copy of the project, with your project's test command and tools.
- **Test** — Hades runs your project's tests itself. An agent cannot say they passed. When they fail, the task goes back to Build. If Hades cannot run or confirm the tests for an outside program, the task goes on to Review with that said plainly and waits for you at Merge.
- **Review** — Mira reads the change and sends it back if something is wrong. An agent never reviews its own work.
- **Merge** — You see the change and decide. Only you press the merge button.

The sidebar groups tasks under their station, with the ones that need you first. The **Project board** at the foot of the sidebar shows which teammate has which file. A task that needs a file another task has waits without using tokens, and continues from the merged version after the first one merges. **Build anyway** lets it go on at once.

## Choose the AI per task

The chip in the message box switches the program, model and effort for a task, even in the middle of a running station. The new task form has the same chip. In **Settings → General → Agents run in**, you can choose the default for new tasks instead of the built-in loop.

| Service | Who you pay | How to connect |
| --- | --- | --- |
| OpenRouter | OpenRouter, for what you use | In the browser, or with a key |
| ChatGPT plan | Nothing extra; work counts toward your plan | Sign in in the browser |
| OpenCode | Your Go plan or your balance | With your OpenCode key |
| Claude | Anthropic, for what you use | With an API key |
| Your own server | Depends on the server | With its address |

A Claude Pro or Max plan does not work in Hades because Anthropic does not allow it in other apps.

**Codex CLI, OpenCode CLI and Pi CLI (preview)** run Spec, Plan, Build and Review with their own sign-in, context and tools. Hades still owns the task, copy, log, approvals, tests, review and merge. The CLI must be installed and signed in; Codex is looked for with the ChatGPT app first, OpenCode at `~/.opencode/bin/opencode` and Homebrew then PATH, and Pi on PATH (`HADES_CODEX`, `HADES_OPENCODE` and `HADES_PI` override). These harnesses run outside Hades's command sandbox; read [Safety](/safety/) before using them.

Hades starts with a token limit of 1,000,000 for one task (built-in engine only) and 2,500,000 for a day, with two tasks at once. You can change or clear them in Settings. The daily limit holds back new tasks only; a task that has begun keeps going. Codex, OpenCode and Pi have no per-task token limit, though their tokens still count in the day's total. A task waiting for its turn when you close Hades stays paused until you resume it.

## Shape the team

The team is yours. Each teammate has a name, a face, instructions and the model you choose. Project files can add agents, give them a mode, cap their steps, pick a model, and set permissions.

- **Agent profiles** live under `.claude/agents`, `.agents/agents`, `.opencode/agents` or `.hades/agents`, or in `.hades/agents.json`. A profile whose ID matches a teammate changes that teammate; any other ID becomes a subagent.
- **Permissions** use ordered rules with `allow`, `ask` and `deny`. `ask` pauses a tool call and shows you **Allow once** or **Refuse**. Subagents cannot ask you; an `ask` rule inside one behaves like a refusal.
- **Subagents** run in the background while you keep working. They get their own session, workspace sandbox and filtered tool list, and report back to the parent.
- **Rules and skills** in the project tell agents how to work. Hades reads compatible skills from `.agents/skills`, `.opencode/skills` and `.claude/skills`; later folders win.

## GitHub and pull requests

GitHub sign-in is optional. Open **Settings → GitHub** to connect Hades through GitHub's device flow. Only Hades talks to GitHub: agents never get the sign-in.

Send a finished task to GitHub as a pull request. When a check fails or somebody comments, tick it and the team works on it again. Comments from people outside the project reach an agent only when you tick them. Nothing is sent, answered, approved or merged until you press the button, and automation files are shown in red first.

## The tools beside the line

Open **Browser** to run a project's app and look at its pages inside Hades, **Terminal** for your own shell, and **Notebook** to write Markdown notes beside a task. The notebook is kept per project and task; you can also read source files and changes without leaving the window. On Windows preview, running a project's app and viewing its pages inside Hades are not there yet.

## Safety and privacy

Read [Safety](/safety/) before using Hades on a project whose loss or leak you could not live with. **Nobody outside our team has checked the protection yet.** The built-in harness runs commands in a closed box: your home folder and keys stay out, network access asks once for the exact command, and Hades runs your tests. The system enforces those rules; if the sandbox cannot start, the command does not run.

Privacy is simple: your code goes to the model service you choose, to GitHub when you send it there, and to your own team's computer if you join one. Keys stay in your computer's key storage and are not passed to agent commands or written to logs. See [Privacy](/privacy/) for what the app and this website send.

## Install, update and remove

- **Mac:** open the disk image and drag Hades to Applications. It needs an Apple chip and macOS 15 or newer.
- **Linux:** unpack the tarball and run `./install.sh`. It needs no administrator and names anything missing: `git`, `bubblewrap`, `passt` and `libsecret`. It needs a desktop from 2024 or newer.
- **Windows:** run the installer. It needs Windows 11 x64 and Git for Windows 2.98 or newer, installed for all users. It installs under `%LOCALAPPDATA%\Programs\Hades` with shortcuts and an uninstaller.

Hades checks for signed preview updates when it starts and then every hour. On Mac and Linux, **Restart to update** changes over in place. On Windows preview, Hades tells you when a new version is ready and opens the [download page](/download/); run the new installer to replace the old version. Your data and keys are untouched.

To remove Hades, disconnect services and GitHub in Settings, close Hades, then remove the app. On Mac move it to the Trash; on Linux run `./install.sh remove`; on Windows uninstall it from **Settings > Apps**. Delete the data folder too if you want your settings and logs gone; unmerged work is in there, so look first. The exact folders are in [Help](/help/).

## Get help and follow the roadmap

- [Help](/help/) — installing, first start, models, token counting, GitHub, failures and data folders.
- [Roadmap](/roadmap/) — what has shipped, what comes next, and what is still open.
- [What is new](/new/) — every preview release and its notes.
- [Safety](/safety/) and [Privacy](/privacy/) — the protection model and what leaves your computer.
- [Licences](/licences/) — third-party work that ships with Hades.

Hades is a preview and a work in progress. See the [roadmap](/roadmap/) for the gaps we know about, and report a security problem privately as described in `SECURITY.md` in the repository rather than in a public issue.
