# Safety

Hades lets AI agents run commands on your computer. This page says what holds them back, and what does not.

**Nobody outside our team has checked this protection yet.** Hades is in preview. Do not use it for a project whose loss or leak you could not live with.

## What an agent cannot do

- **Merge.** Only a person can. An agent cannot approve its own work either, and the tests are run by Hades, not by an agent.
- **Change files outside its folder.** Each task has its own copy of the project and a private folder for temporary files. On Mac and Linux the tasks of one project also share a folder for downloaded packages, so a command of one task could change a package that another task of the same project uses. An agent that only plans or reviews cannot change the copy.
- **Read your files elsewhere.** Your home folder, your documents and your SSH keys stay closed.
- **Use the internet by itself.** It asks. You see the exact command and allow it once, or refuse.
- **Get your keys from Hades.** Keys stay in your computer's key storage. They are not passed to an agent's commands, and Hades removes them from its logs.
- **Use Git.** Hades makes the commits, and it does not run Git hooks.

Your system enforces the rules about files and network, not the agent's good will. On a Mac it is Apple's sandbox, on Linux it is bubblewrap, and on Windows it is an AppContainer. If that cannot start, the command does not run.

This applies to the built-in harness. The optional Codex CLI, OpenCode CLI and Pi CLI harnesses are different: whether chosen as the default in Settings or picked from a task's message box, they run outside Hades's command sandbox, so Hades's file, network and approval rules do not wrap the CLI process. Codex applies its own `read-only` or `workspace-write` sandbox; OpenCode runs with `--auto` and its own permissions. Pi has no sandbox at all: it gets no shell and no way to change files except at Build, where its commands can reach anything your account can. Codex and OpenCode each get a temporary copy of their own login record; Pi uses its login in place. User plugins and hooks are left out, but each can still read files your account can read. Use them only when you accept that boundary; the built-in harness remains the default.

## What it still can do

- **Read all of the project's copy.** That is everything in Git, so also a password that somebody once committed.
- **Read programs and system files.** That includes `/usr` and `/etc`, on a Mac also Homebrew and Xcode, on Linux also `/opt`, and on Windows `C:\Windows` and programs installed for all users. Folders that you name as toolchains in Settings can be read as well.
- **Learn whether a file exists.** On a Mac a command that knows a path can see its size and date, but not what is in it. On Linux and Windows it cannot see the file at all.
- **Use your computer's time and disk.** A command ends after a time limit. There is no limit on memory or disk space.
- **Write bad code.** Read it before you merge.
- **Make a new `.git` folder on Windows or Linux.** It cannot change an existing `.git`, but it can create one inside its worktree. Hades stages changes without looking inside any `.git` folder, so this cannot make Hades run a program.

## When you open a door

**Allow once** gives one command the whole internet and your home network, and on a Mac also other programs on this computer. It could send the project's copy anywhere. Allow only what you understand.

**Commands may use servers on this computer** is a switch for a new task, and off at first. With it on, tests reach every server on this computer, databases included. On Windows, run `hades-sandbox.exe --setup-local` once as an administrator first so the local sandbox is allowed to reach this computer's servers.

**Run this app** starts the project's own program in the same closed folder, but it can reach other programs on this computer. On a Mac it also learns the names of files that change anywhere on it. If packages must be installed first, that step has the internet. On Windows, running the app and viewing its pages inside Hades is not available in this preview.

**The terminal is yours.** It is an ordinary terminal with all your rights. No agent types in it.

## GitHub

If you connect GitHub, only Hades itself talks to it. Agents never get the sign-in, and their commands cannot reach GitHub.

- **You press.** Hades sends, answers, approves and merges only when you do.
- **You choose the projects.** Hades can write to the projects you pick on GitHub, so pick only those you need.
- **Strangers have to go through you.** Comments by people outside the project reach an agent only when you tick them.
- **Automation files are shown in red.** They run on GitHub and may use the project's passwords, so Hades asks you to read them before it sends them.

## After the merge

The closed folder protects you while the agents work. Once you merge and start the program yourself, the code runs with your rights, like any other code. This is the moment that matters most, so read the changes. Hades warns you when an agent changed the tests.

Text can also mislead an agent. A file in your project, a page it looks at or a comment on GitHub may hold instructions meant for it. The rules above hold even then, but the code it hands you may be worse.

## Tell us about a hole

Please write to the address on this site before you tell others, and say how to repeat it. We answer, we fix it, and we name you in the news if you want that.
