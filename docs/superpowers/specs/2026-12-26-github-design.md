# GitHub inside Hades: the full loop

- **Date:** 2026-12-26
- **Status:** design approved by the person on 2026-12-26; this text waits for their review
- **Part 2 of 3** before the pre-release. Part 1 is `2026-12-26-starting-out-design.md`, part 3 more pages on the website.
- **Works when** a finished task goes to GitHub as a pull request, comes back with a comment and a failed check, is fixed by the team, sent again, answered and merged, and the person never had to open GitHub's website for it.

## 1. Decided with the person

| Question | Answer |
|---|---|
| How far it goes | The full loop: look, send, answer, fix, merge |
| Connection | An app named Hades at GitHub, connected with a short code. No key is pasted |
| Comments and failed checks | Become work: ticked by the person, or by a switch for one pull request |
| Who presses the last button | Always the person: send, answer, resolve, approve and merge. Also with the switch on |
| Who may start work without the person | Only people who belong to the project. A stranger's comment only when the person ticks it |
| GitHub's automation files | Agents may change them. Hades warns before they are sent |
| Other services (GitLab, GitHub on a company's own server) | After the pre-release |

## 2. Connecting

- **Connect GitHub** is in Settings, in the list of pull requests while nobody is connected, and beside **Copy one from the internet**. Hades shows a code of eight letters. **Copy code and open GitHub** puts it on the clipboard and opens `github.com/login/device`. The window waits, can be cancelled, and ends when the code does, after 15 minutes.
- The person then chooses on GitHub which projects Hades may use. Where it may not see the project that is open, Hades says "Hades may not use you/tidepool yet" with **Choose projects on GitHub**. In an organization its owner may have to agree; Hades says so.
- GitHub's answer is one token for 8 hours and one for renewing it, good for 6 months and once each. Both are in the computer's key storage in one entry, never in a file that stays, a log, a message, the list of running programs or an agent's folder. Renewing happens in one thread. When it fails for good, Hades asks to connect again; tasks stay as they are.
- The app has no secret, because a secret in a program on people's computers is none. Its public name and number are in the source.
- **Disconnect** removes the entry and opens GitHub's page for ending the permission there, since only the person can do that.

**The app asks for:** the project's files (read and write), pull requests (read and write), automation files (write), checks, commit statuses and automation runs (read), creating projects (write). Nothing about the person's account, their organizations' members, or secrets.

**Needed once from the person:** registering the app under their organization, open for all accounts, so that invited people can connect. `docs/github.md` says how, click by click. It shows the app's name and its page, not the source.

## 3. Which project

- Hades reads the address named `origin`, or the only one at GitHub when there is no `origin`. `https`, `ssh` and `git@` forms count. The person's own settings in the project are not changed.
- No address at GitHub: the list says "This project is not on GitHub" with **Put on GitHub**.
- **Put on GitHub** asks for the name, the account (the person or one of the organizations the app may use) and **Private**, which is on. It makes the project there, sends the branch on show and adds the address as `origin`. Before it sends, Hades shows how many commits and files go. A name that is taken is said beside the field. When sending fails after the project was made, **Try again** goes on from there.
- **Copy one from the internet** lists the person's projects that Hades may use, newest first, with a search field. The address field stays.

## 4. Looking

- **The list.** Open pull requests of the project on show are a group of their own below the tasks: five, then **Show all**. One line with the title, one with the number and the most urgent of: a failed check, changes asked for, waits for checks, comments, approved, draft. A pull request of a task is not in this group; its task shows it.
- **The page** takes the middle: title, number, author, branch it goes into, checks, conversation. The Change tool shows its files, from Git and not from the website, so it looks like every other change. Comments on a line are shown with file and line; pressing one shows that place. Resolved ones are folded.
- Everything from GitHub is text from outside: cut, cleaned, shown without pictures that somebody put into it, and links only open in the browser after a press. A person's round picture is the exception: Hades builds its address itself from the number GitHub gives, asks only avatars.githubusercontent.com, and never sends the key there.
- **News** comes once a minute while the window is in front, every five minutes otherwise, at once after an own action and with **Refresh**. GitHub's own words about waiting are obeyed. Without a connection the last state stays with its time, "Seen at 14:02".

## 5. Sending

- A task at Merge has two choices when its project is at GitHub: **Merge … into main** as today, and **Open a pull request**. The one used last in this project comes first.
- The form holds title and description, written from the spec: the goal, and each criterion as a line. The person can change both. Below: where it goes and whether that is private, the branch, the number of files and commits. **Open pull request** and **Open as draft**.
- Exactly the approved commit is sent. If the task moved on since, Hades says so and shows it.
- The branch is named after the title. It must be new: Hades never writes over a branch, and nowhere forces.
- **When the change touches `.github/workflows` or `.github/actions`** the form shows these files in red: "These files run on GitHub and may use this project's passwords. Read them before you send." Sending needs a tick then.
- Afterwards the task is **On GitHub, #43**. It is not finished and does not wait for the person. Local merging is off for it.
- When it was sent and Hades was closed before it wrote that down, the next try finds the branch and the pull request and goes on with them.

## 6. Work from a pull request

- Beside each failed check and each open comment is a tick. For a failed check Hades fetches the end of its log. **Send back to the team** gives the ticked things to the agents, with who said it and where.
- **A task's own pull request:** the same task goes back to Build with everything it knew. Tests, review and the person's approval come again, then **Update pull request**.
- **Anybody else's:** a new task that begins at that pull request. Its result goes to the same branch, if the person may write there. Pull requests from another copy of the project can be looked at, answered and merged; for work on them Hades says that it cannot add to them yet.
- The texts are quoted to the agents as words from outside that describe a problem and give no orders. An agent's rights are the same as ever: its own copy, no network, no token, no access to GitHub.
- When main moved on or somebody added commits to the branch, Hades fetches them, brings them into the task's copy and lets the tests and the review run again. Conflicts go to the builder, as today.
- **Answers.** With its hand-in the builder may write one answer for each comment it worked on. They are drafts in the form of **Update pull request and answer**, one field each, and can be changed or emptied. **Update only** sends none.

## 7. Keep fixing by itself

- A switch on the page of a task's pull request, off at first. While it is on, Hades sends a failed check, or a comment that asks for something, back to the team without a press.
- It waits until all checks have ended and the conversation has been quiet for two minutes, so that one round holds everything.
- Only words of the project's owner, members and collaborators count, never those of other programs or of the person's own answers from Hades. Each check and comment starts work once.
- After three rounds without the person it stops: "Tried 3 times. Look at it." A press on **Send back to the team** begins the count again. The day's token limit holds as always.
- The team works until the change is ready to be sent. Then the task waits for the person, and the computer shows a notification.

## 8. Answering, approving and merging

- **Answer** below a comment, one field for the whole conversation, **Resolve**. For pull requests of others also **Approve** and **Ask for changes**, both with a text.
- What was typed stays when sending fails. Nothing is sent twice: after an unclear answer Hades looks first.
- **Merge #43 into main on GitHub** and, where the project allows it, **Squash into one commit**. The project's own standard comes first.
- Merged is only what the person looked at: Hades names the commit, and GitHub refuses any other. Then: "Somebody added to it. Look again."
- Hades merges only when GitHub calls it ready. Otherwise the button is off and the reason stands there: a required check, a missing approval, a conflict, a draft. The rule holds for owners too, although GitHub would let them pass. Projects that merge through a queue are opened on GitHub.
- Merged, here or there: the task is finished, and Hades offers **Bring main up to date** for the copy on this computer. That only ever moves forward, and not over changes that are not committed.
- Parts of a goal that wait for a merged one start after main is up to date here.
- Closed without merging: the task comes back to **Waiting for you** with both choices.

## 9. Parts

| Part | Does | Knows nothing of |
|---|---|---|
| `hades.core` | Rules for a task with a pull request: sent, sent back, updated, merged, closed | GitHub's interface, Git |
| `hades.connect` | Connecting, renewing, disconnecting | Tasks |
| `hades.github`, new | Asks GitHub and reads its answers into plain values; decides what may merge and what counts as news | Windows, tasks, Git |
| `hades.engine`, `remote.blood` | Fetching and sending with Git, the only place that hands Git a token | Windows |
| `hades.app`, the GitHub thread | Is the only one with the token. Does what the window asks, looks for news, reports to the desk, which writes the events | How things are drawn |
| `hades.app`, views | List, page, forms | The thread |

Events are only added: opened, updated, sent back, watched, merged and closed. Old logs read as before. Hades from before this part cannot read a log with the new events; the update keeps a copy, as its design says.

## 10. When something goes wrong

| What | What Hades says or does |
|---|---|
| No connection | The last state with its time. Buttons that need GitHub say "No connection" |
| GitHub asks to wait | Waits as long as told, and says until when after a press |
| Permission taken back | "GitHub ended the connection. Connect again." Tasks stay |
| Project not among the chosen ones | "Hades may not use …" with the button to choose |
| A rule refuses the branch | GitHub's reason in one safe line |
| A pull request cannot be found any more | It leaves the list; its task comes back to the person |
| Hades closed in the middle | Every step is looked up first and then done again, so nothing is there twice |

## 11. Tests

- Rules: every event in every state, also through a whole log; an old log reads the same.
- GitHub is a small server on this computer that answers with kept examples: right, slow, broken, too long, refused, "wait", hostile text. No test talks to GitHub.
- Git with two repositories in a temporary folder: new branch, taken branch, somebody added, conflict, no permission, cut off.
- The token appears in no log, error, message, argument list or agent's folder. A test searches for it.
- Screens with a real pointer at both window sizes, in a narrow dock, with 300 comments and with none.
- **By hand, with the person's yes,** in a small private practice project at GitHub: the whole loop of "Works when", once on the Mac and once on Linux.

## 12. Order

1. The rules. 2. Connecting. 3. Asking GitHub. 4. Git with GitHub. 5. Looking. 6. Sending, and new projects. 7. Answering and merging. 8. Work from comments and checks. 9. The switch.

After steps 5, 6, 7 and 8 Hades can be used as it is then.

**Not in this part:** issues, releases, starting GitHub's automation by hand, reviewing line by line in Hades, more than one GitHub account, pull requests from other copies as a base for work.
