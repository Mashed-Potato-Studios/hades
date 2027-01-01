# Help

## Install on a Mac

You need a Mac with an Apple chip and macOS 15 or newer.

1. Open the [download page](/download/) and download Hades for Mac.
2. Open the file and drag Hades into Applications.
3. Open Hades. macOS asks once whether you want to open an app from the internet.

Git comes with Apple's command line tools. If your Mac has none, macOS offers to install them the first time Hades needs Git.

## Install on Linux

You need a 64-bit computer, x64 or ARM, and a desktop with Wayland or X11.

1. Open the [download page](/download/) and download Hades for your kind of computer.
2. Unpack the file and run `./install.sh` in its folder. It needs no administrator.
3. If something is missing, it names the programs and the line that installs them. They are `git`, `bubblewrap`, `passt` and `libsecret`.
4. Open Hades from your menu, or type `hades`.

Without `bubblewrap` agents cannot run commands. There is no way around that, because it is what keeps them inside their folder. Ubuntu 24.04 and newer do not let it start, so agents cannot run commands there yet.

You need a system from 2024 or newer, such as Fedora 40, Ubuntu 24.04, Debian 13 or Arch.

## Install on Windows

You need Windows 11 x64 and Git for Windows 2.98 or newer, installed for all users. The 2.98 release candidate works.

1. Open the [download page](/download/) and download Hades for Windows.
2. Run the installer and follow its steps. It installs Hades for your account under `%LOCALAPPDATA%\Programs\Hades` and adds Start Menu and Desktop shortcuts.
3. In Settings, add folders with the tools your projects use under **Toolchain folders**, for example `C:\Program Files\nodejs, C:\Python314`. Agents can read these folders and run their programs inside the sandbox.

Agents' commands run in a Windows AppContainer with Git Bash. Without Git for Windows 2.98 or newer, or if `hades-sandbox.exe` is missing, agents cannot run commands.

If a task should reach servers on this computer, such as a local database, run this once from an administrator PowerShell in the installed folder:

    cd "$env:LOCALAPPDATA\Programs\Hades"
    .\hades-sandbox.exe --setup-local

That adds the local sandbox to Windows' loopback exemption list. Ordinary commands and tests need no administrator.

Windows is a preview: running a project's app and looking at its pages inside Hades, and changing over to a new version by itself, are not there yet. Agents can run commands and tests, and a new version is installed by running the new installer. If you installed an older zip by hand, remove that folder after installing the new version.

## New versions

Hades checks for signed preview updates when it starts and then every hour. When one is ready, a card at the foot of the sidebar offers it; **See what is new** lists the changes. If your installed version still asks for a link and you have never had one, install the current version from the [download page](/download/).

When a version is ready, Hades says so below your tasks. **Restart to update** changes over. If agents are working, Hades waits for them first. If the new version does not start, you get the one before back, with your data as it was.

In About you can also look at once, turn the daily look off, or choose nightly versions if your invite has them. If Hades cannot change itself where it is, for example because the folder is not yours to change, **Open my download page** brings you to the file. On Windows, Hades tells you when a new version is ready and opens the download page; run the new installer to replace the old version.

## The first start

1. **Connect a model.** Agents need one to work. See below.
2. **Add a project.** Create a new one, open a folder, or copy one from the internet. If the folder does not use Git yet, Hades can start it for you. Agents work in a copy of their own, so your files stay as they are until you merge.
3. **Create a task.** Say what should be done, as you would to a colleague. An agent then writes the spec, which also names the command that tests your project. Check that command before you approve, because Hades tests the work with it.

Hades does not run Git hooks. If your project relies on checks in hooks, put them in the test command too.

## Which models work

| Service | Who you pay | How to connect |
| --- | --- | --- |
| OpenRouter | OpenRouter, for what you use | In the browser, or with a key |
| ChatGPT plan | Nothing extra. The work counts toward your plan's limits | Sign in in the browser |
| OpenCode | Your Go plan or your balance | With your OpenCode key |
| Claude | Anthropic, for what you use | With an API key |
| Your own server | That depends on the server | With its address |

A Claude Pro or Max plan does not work here, because Anthropic does not allow it in other apps.

### Codex CLI and OpenCode (preview)

In **Settings → General → Agents run in**, you can choose **Codex CLI**, **OpenCode CLI** or **Pi CLI** as the default for new tasks instead of the built-in loop. On the new task form, the chip in the text box chooses the program, model and effort for that task; the parts of a goal use the same. For any task, the AI chip in its message box shows the logo of the program in use and switches between Built in, Codex, OpenCode, Pi and any model and effort they offer, on the fly, even mid-task; a running station stops and starts again with the new AI. The CLI runs Spec, Plan, Build and Review with its own sign-in, context and tools; Hades still owns the task, worktree, log, approvals, tests, review and merge.

- The CLI must be installed and signed in. On a Mac Hades looks for the Codex CLI bundled with the ChatGPT app first; OpenCode is looked for at `~/.opencode/bin/opencode` and Homebrew locations, then PATH (`HADES_CODEX` and `HADES_OPENCODE` override either).
- Neither CLI is inside Hades's command sandbox. Codex uses its `read-only` / `workspace-write` sandbox; OpenCode runs with `--auto`. Hades's network decisions, `.git` protection and approval popups do not wrap them. Read **Safety** before using these modes.
- Notebook, page looks, subagents and Hades permission rules are not bridged into those CLIs yet. Codex starts a fresh session each run. Hades' own engine, OpenCode and Pi continue the same station's conversation after a pause, a restart of Hades, a refused hand-in or failed tests sent back to Build, while the program, model and teammate stay the same; a new Review starts fresh. Their kept conversations can be read only by your own user account, and are deleted when the task is merged, cancelled or deleted and when Start fresh deletes the tasks. **Begin again** beside **Resume** on a paused task deletes its kept conversation before resuming.
- Hades counts the tokens Codex, OpenCode and Pi report toward the task and the day's total, but it sets no per-task token limit for them; **Tokens per task** counts only for Hades's own built-in engine. The daily limit holds back new tasks only; a task that has begun keeps going. A Codex turn or OpenCode step can overshoot before reporting, and a Codex run that you stop reports no usage.

Agents use far more text than a chat does. Start with a small task and look at the cost at your service. Hades starts with limits: 1,000,000 tokens for one task (built-in engine only), 2,500,000 for a whole day, and two tasks at once. You can change them in Settings; an empty field is no limit. The daily limit makes new tasks wait until you resume them or the next day, while tasks that have already begun keep going. Resuming a task held back by the daily limit lets it go on.

## Several tasks in one project

Each task works in its own copy of the project, so half-finished work never gets in another task's way. The **Project board** at the foot of the sidebar shows which teammate has which file. Press it for the whole list.

- A task takes the files of its plan before it builds, and keeps them until it is merged or cancelled.
- When two tasks need the same file, the second one waits without using tokens. It goes on by itself, from the merged version, when the first one is merged. **Build anyway** lets it go on at once; a clash is then sorted out at Merge.
- When an agent turns to a file its plan did not name, Hades takes it or, if another task has it, stops the agent and lets it wait. Codex, OpenCode and Pi edit on their own, so Hades looks every few seconds and can only stop them just after.
- Planners are told which files other tasks are changing or merged in the last day, so nobody writes the same thing twice.

After a merge Hades removes the task's copy and its private folder, and keeps its branch.

## Counting tokens

Hades counts only its own tokens. It cannot see how much of your subscription is left or what other apps use, and text that a service remembers and reads again is not counted although it may cost a little. Set the day's limit to suit your plan.

## GitHub

You do not need GitHub. With it, a finished task can become a pull request instead of a merge on your computer.

1. In Settings press **Connect GitHub**, then **Copy code and open GitHub**. Enter the code there.
2. On GitHub choose the projects Hades may use. **Choose projects on GitHub** brings you back to that choice.
3. When a task reaches Merge, press **Open a pull request**. You see the title, the text, the branch and the number of files before anything is sent.
4. The pull request then shows its checks and comments in Hades. Tick what should be fixed and press **Send back to the team**.
5. When the work is ready again, press **Update pull request**. When GitHub allows it, merge from the same page.

A project that is not on GitHub yet can go there with **Put on GitHub**. It is private unless you change that.

**Keep fixing by itself** is a switch on a task's pull request, off at first. With it on, failed checks and comments by members of the project go back to the team without a press, up to three times. You still send the result.

To end it, press **Disconnect** in Settings. Hades then opens GitHub's page, where you can take the permission away as well.

## What you decide

- **Spec.** An agent writes down what finished means. You approve it, change it or send it back.
- **Network.** When an agent needs the internet for a command, you see the exact command and allow it once, or refuse.
- **Merge.** You see every changed line and the test result. Nothing reaches your branch before you press Merge.
- **GitHub.** Signing in, sending, answering, approving and merging there each wait for your press.

You can also send a message while an agent works, or press **Take over** and do a step yourself.

## When something fails

**"No model is connected."** Open Settings, connect a service and choose at least one model for your agents.

**"The model provider refused."** The rest of the line is the service's own answer. Most often the key has ended or the credit is used up.

**"The tests could not run."** Try the test command in the terminal inside Hades. An agent's folder is a fresh copy, so files that Git ignores are not in it, and neither are installed packages.

**"The tests reached the time limit."** Raise the minutes per command in Settings, or make the test command run fewer tests. With Codex, OpenCode or Pi the task goes on to Review with the tests unconfirmed.

**"Hades could not confirm the tests."** The tests did not run or could not be checked in Hades's sandbox for the reason shown. Look at the tests more closely before you decide at Merge.

**"Agents cannot run commands, because bubblewrap is not installed."** Install it with your system's package manager and try again. Hades does not need a restart.

**"Agents cannot run commands, because Git Bash could not start inside the Windows sandbox."** Install Git for Windows 2.98 or newer for all users, then try again. Hades does not need a restart.

**"Agents cannot run commands, because Hades is missing its Windows sandbox program."** Run the installer again to put `hades-sandbox.exe` back beside `hades.exe`.

**"Agents cannot run commands, because Hades could not give its sandbox access to ..."** Install that program for all users, or move the folder somewhere your account can read, or add the folder in Settings under Toolchain folders.

**"This computer's key storage could not be read."** Unlock it. On a Mac that is the login keychain. On Linux it is the keyring of your desktop. On Windows it is Credential Manager.

**"Hades cannot start."** The window names the file that cannot be read. Hades never throws your data away to get going again.

## Where Hades keeps its data

| System | Folder |
| --- | --- |
| Mac | `~/Library/Application Support/Hades` |
| Linux | `~/.local/share/hades` |
| Windows | `%LOCALAPPDATA%\Hades` |

It holds the settings, the log of every task and the agents' copies of your projects. Your keys are not in it. They are in your computer's own key storage, under the name `hades`, together with your sign-ins.

## Remove Hades

1. In Settings, disconnect every service and GitHub. That removes their keys and sign-ins from this computer.
2. Close Hades.
3. On a Mac, move Hades from Applications to the Trash. On Linux, run `./install.sh remove` in the folder you unpacked, or in `~/.local/share/hades-app` in the folder of your version. On Windows, uninstall Hades from **Settings > Apps**.
4. Delete the folder named above if you want your settings and logs gone too. Work that you have not merged is in there, so look first.

Branches that begin with `hades/` stay in your projects. Delete them with Git if you do not need them.
