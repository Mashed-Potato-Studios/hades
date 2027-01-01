# The best parts of Pi, in Blood

- **Date:** 2027-01-01
- **Status:** approved on 2027-01-01. Parts 0, 1 and 2 are built, reviewed and released together as 0.1.27. Still missing: a real run with Hades' own engine, which needs an API key.
- **Why:** tasks given to Hades stop before they are done. Pi is an open-source coding agent that keeps going where Hades pauses. We take the ideas that make the difference and write them in Blood, so that a task you give Hades ends as finished work.
- **Builds on:** [Agent foundations from Pi, OpenCode and T3 Code](2026-12-28-agent-foundations-design.md), which first looked at Pi.

## 1. What was read

- **Pi's source**, `earendil-works/pi` at commit `3ae0194` (2027-01-01). About 309,000 lines of TypeScript, MIT licence. Read closely: the agent loop, the file and command tools, conversation summaries, retries, argument checking, session files and the RPC mode. Not read: most of the terminal interface and plugin code.
- **The Pi Roam book**, `rcarmo.github.io/pi-roam-plugins/book`, which describes Pi Roam 1.12.0. Useful for how a conversation survives a crash. Most of the rest is about its server, plugins and shared workspaces.
- **Hades' own history**, from a copy of the database on this Mac, to see which problems really happened.

## 2. What goes wrong in Hades today

From the history of this Mac. It is a small sample from one person, so it shows what happens, not how often it happens to everyone.

| What happened | Count |
|---|---|
| Failed tool calls in total | 65 |
| of those, commands that failed | 41 of 179 commands |
| of those, page looks that failed for want of a saved run command | 23 of 23 looks |
| of those, a refused hand-in | 1 |
| Failed `edit_file` calls | 0 of 13 |
| Failed Hades test runs caused by the computer, not the code | 12 of 12 |

Two things stand out:

- **Hades stopped work that was not broken.** All 12 failed test runs were the computer's fault: a broken Node install 8 times, no network for pnpm 3 times, `blood` not found once. One designer was paused for "5 failed tool calls".
- **Starting over is expensive.** One task (`t1798650310632`) ran the builder three times. Each run began from nothing. Together they used 1.54 million tokens.

Exact-match edits have not failed here yet. The forgiving edit in part 1 is insurance for weaker models, not a fix for a problem seen on this Mac.

## 3. Pi compared with Hades

"Hades" here means 0.1.26, before parts 0 and 1.

| Situation | Pi | Hades 0.1.26 |
|---|---|---|
| Tool calls keep failing | Every failure goes back to the model as a result. The loop never pauses for it. | Pauses after 3 same failures, 5 failures without progress, or too many calls without a change |
| A command takes too long | A failed result the model can read | Pauses the task |
| The reply is cut off | Keeps it and answers its tool calls as failed, so the model tries again | Throws the whole reply away and asks for a shorter one |
| A long file | Cuts at whole lines, 2,000 lines or 50 KB, and says how to read on | Loses the middle, without saying how to read it |
| Long command output | Shows the end and saves all of it in a file | Shows the start and the end; the middle is lost |
| An edit that nearly matches | Also matches across trailing spaces, curly quotes, dashes and special spaces | Exact match only |
| The conversation gets too long | Sums up older messages, keeps about 20,000 recent tokens and a list of files read and changed | Sums up at 150,000 tokens, without exact file lists |
| The connection drops | Retries, and knows a used-up plan is not worth retrying | Retries 4 times in its own engine; some plan limits were retried too |
| The app stops halfway | The conversation is a file, so it can go on | The conversation is only in memory, so it starts over |

## 4. Approaches

1. **Take the best parts into Blood. Chosen: it is what you asked for.** Hades stays one native program with its own log, permissions and sandbox. Each idea is small enough to test alone. We must follow Pi's improvements by hand.
2. **Port all of Pi.** Rejected. It is 309,000 lines, much of it a terminal interface and plugin system Hades does not need, and the port would be out of date before it was done.
3. **Run Pi itself as Hades' engine over its RPC mode.** Less code to write, but every user would need Node and Pi, and Pi has no sandbox of its own. People who want Pi can already pick it as an outside program.

## 5. Goals and limits

**Goals**

- A task ends as finished work or with a question only a person can answer.
- A problem on the computer never counts as bad work by the agent.
- Going on after a stop continues the same conversation instead of paying for it again.
- This holds for Hades' own engine and for OpenCode, Codex and Pi.

**Not goals**

- Pi's terminal interface, plugin system, Code Mode, server and shared workspaces.
- Running several tools at once. It makes approvals and the log harder to follow and has not been the problem.
- Talking to an agent while it works. Pi does this well. It is worth its own spec later.

**Must stay true**

- Hades never merges untested work by itself.
- Approvals, the sandbox and the hiding of secrets do not get weaker.
- Hades' own engine keeps its token limit for each task, because you pay for those tokens directly.
- No login record is left behind in a folder Hades keeps.
- Everything is written in Blood, with no new dependency.

## 6. Part 0: tasks run to the end (built)

Not from Pi. This is the middle ground you asked for first, and the other parts stand on it.

- OpenCode, Codex and Pi have no token limit for each task. The daily limit only holds back tasks that have not begun.
- The time limit counts 30 minutes of silence, not 30 minutes of work.
- When Hades cannot run its tests because of the computer, work from an outside program goes on to Review marked as unconfirmed. You see a warning above the Merge button, and Hades never merges it by itself.
- A real test failure still goes back to the builder, at most 3 rounds.

**Checked:** all 1,785 tests pass (core 111, engine 398, app 1,276). Two real OpenCode runs with DeepSeek reached Merge without a pause, one of them through the unconfirmed path. **Not checked:** long tasks, real Codex and Pi runs, Windows and Linux.

## 7. Part 1: Hades' own engine (built, one check open)

1. **Nudge, don't pause.** Repeated failures give the model a plain note to try another way. Only one thing still stops it: the same call with the same output failing 10 times with no change in between.
2. **A command that runs out of time** is a failed result the model reads.
3. **A cut-off reply** is kept, and its calls are answered as not run. If the conversation is full, it is summed up first.
4. **`read_file`** cuts at whole lines and says how to read on.
5. **Long command output** is saved to a file the agent can read, with secrets removed and a size limit.
6. **Edits forgive** trailing spaces, quote and dash styles, special spaces and Windows line endings. Changes sent as one object or as JSON text also work. An edit that matches more than one place is still refused. Only the matched text changes; Pi also rewrites other quotes and dashes on the same line, and we do not copy that.
7. **Summaries** list exactly which files were read and changed, and more "too long" errors lead to a summary.
8. **Used-up plans** are never retried. Hades says so at once.

Pi's MIT notice (Copyright (c) 2026 Earendil Inc.) goes into Hades' licence list, because parts of this follow Pi's code closely.

**Done when:** each item has a test that fails without it, the three suites pass, and a real task with Hades' own engine reaches Merge.

**Checked:** all 1,806 tests pass (core 111, engine 419, app 1,276). The review found four problems and all are fixed. **Not checked:** a real task with Hades' own engine, which needs an API key, and Windows and Linux.

## 8. Part 2: pick up where it stopped (built, one check open)

### 8.1 When the conversation continues

The same station of the same task continues after a pause, a refused hand-in, failed tests sent back to the builder, a lost connection, or a restart of Hades. It starts fresh when the program or model has changed, the saved conversation is missing or damaged, or you choose **Begin again**. The reviewer always starts fresh, so its judgement stays independent.

The next message says only what is new, such as the failed test output. If continuing fails, Hades starts fresh once with the full instructions, as today. Continuing may never be the reason a task stops.

### 8.2 Hades' own engine

Save the conversation as the run goes, one JSON line for each message, in the task's private folder. Pi does the same. Write a tool call down **before** running it. After a crash, a call without a result is answered as "interrupted; check whether it took effect", and is never run again blindly. The Pi Roam book gives the reason: a lost reply does not prove that nothing happened.

### 8.3 Outside programs

What the versions installed on this Mac offer:

| Program | Today | Can it continue? |
|---|---|---|
| OpenCode 2.7.0 | New private folder each run, deleted after | Yes: `run --session <id>` |
| Pi 1.10.0 | `--no-session` | Yes: `--session-dir` and `--session-id` |
| Codex 0.25.0 | New private `CODEX_HOME` each run, deleted after | No: `codex exec` in this version has no option for it. Newer versions may. |

These come from each program's help text. OpenCode and Pi were then tried for real and continue.

- Each task and station gets one kept folder, in place of a new one for each run.
- **The login record is removed after every run**, also after a failed one, and copied in again before the next. When Hades starts, it removes any record a crash left behind.
- Codex continues only if the installed version can. Otherwise it starts fresh, as now.

### 8.4 Lost connections in outside programs

When a program ends with a passing error (dropped connection, overloaded, 429, 5xx), Hades waits and continues the same conversation, up to 3 times. A used-up plan, a refused login or an unknown model is never retried. Without a conversation to continue, Hades retries only if the run has not changed any files.

### 8.5 Cleaning up

Saved conversations are deleted when the task is merged or deleted. They can hold code and command output, so only your own user account can read them, and they never leave the computer.

### 8.6 What you will see

One quiet line in the task: "Continued the earlier conversation", or "Began again: the earlier conversation could not be opened". **Begin again** sits beside **Resume** on a paused task. (Settings already uses "Start over" for something else.) There are no new settings.

**Done when:** a task stopped halfway by quitting Hades goes on without reading everything again, for Hades' own engine, OpenCode and Pi; a test shows that no login record is left in a kept folder; the three suites pass; and the continued run's tokens are compared with a fresh start.

**Checked:** all 1,855 tests pass (core 112, engine 461, app 1,282). A real OpenCode task with DeepSeek was stopped halfway, continued the same conversation and reached Merge; the continued run read 1,503 new input tokens, the stopped one 4,102. OpenCode and Pi each continued a conversation in a short real run, and no login was left in the kept folder. **Not checked:** long tasks, and a real task with Hades' own engine.

## 9. Risks

- **An agent that never stops.** Part 1 removes most pauses. The token limit for each task, the 10-times rule and the Stop button remain.
- **A long conversation costs more per step.** Continuing is not always cheaper. That is why part 2 measures it before we claim a saving.
- **Outside programs change their options.** Every one falls back to a fresh start.
- **Windows.** Kept folders and file locks behave differently there, so part 2 needs a real run on the Windows computer.

## 10. Order and release

1. Finish and review parts 1 and 2.
2. Release parts 0, 1 and 2 together as 0.1.27.

DeepSeek 4.1 Flash writes all the code. Claude plans, reviews and runs the checks. Nothing is committed or released without your OK.

## 11. Decided on 2027-01-01

1. **Everything is released together** once part 2 is done.
2. **The builder continues its conversation after failed tests.**
3. **Saved conversations are deleted at merge.**
