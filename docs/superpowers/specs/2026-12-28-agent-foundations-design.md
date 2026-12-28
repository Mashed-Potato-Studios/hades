# Agent foundations from Pi, OpenCode and T3 Code

- **Date:** 2026-12-28
- **Status:** part 1 is built in 0.1.17; parts 2 to 5 are proposed.
- **Why:** a simple blog task spent over 2 million tokens across Build, Test, Review and the designer. The work itself was one Markdown file. The blockers were not the writing: a test command that belonged to the code project, then a page look that could never work, then a designer that paused after five failed looks.

## 1. What the three open-source agents do

Read at their current `main` on 2026-12-28:

- **Pi** (`earendil-works/pi`): `packages/agent/src/agent-loop.ts`, `packages/coding-agent/src/core/agent-session.ts`, `docs/how-pi-works.md`, `docs/compaction.md`, `docs/security.md`.
  - One explicit loop: user message, assistant response, tool batch, results, next response. Tool calls and results are events with start and end.
  - Tool failures are results the model reads. Tools have input schemas and their own precondition messages.
  - Steering messages arrive after the current tool batch; follow-ups wait until the run would stop. Abort stops the run and returns queued work.
  - Context is rebuilt from the session tree. Compaction replaces older entries in later model requests but keeps the full log.
  - Project trust and OS isolation are stated honestly; tools are capabilities, not magic.
- **OpenCode** (`sst/opencode`): `packages/core/src/session/runner/step.ts`, `runner/llm.ts`, `runner/retry.ts`, `session/compaction.ts`, `tool.ts`, `tool/runtime.ts`.
  - A step returns an explicit outcome: completed, retry, compacted, trimmed media, output limit, empty response.
  - Tool input is validated and output normalized at one boundary. A bad call becomes one `Tool.Error` with guidance, not an exception that leaves the step unsettled.
  - Provider retries and context overflow have their own paths. Compaction is measured against the model's real context budget and keeps recent messages verbatim.
  - Tool calls and step endings settle even when a client stops or a sibling tool fails.
- **T3 Code** (`pingdotgg/t3code`): `docs/internals/01_architecture.md`, `03_providers.md`, `docs/user/permission-modes.md`, `docs/user/subagents.md`.
  - Orchestration decisions are event-sourced; external I/O happens after the event commits, in effect workers.
  - Providers declare only capabilities they really have. A capability left on that fails at runtime is a bug, and permission modes are never faked.
  - Every terminal path (completion, Stop, provider error, process exit) settles open tool calls, subagents and pending requests.

## 2. What Hades already has

Hades already has the right large pieces: one append-only event log, explicit task stations, a sandbox per task, provider adapters, permissions, skills, summaries for long conversations and background subagents. The failures in the blog task came from the seams between those pieces:

1. **A tool was offered when its precondition could not pass.** `AgentPage.has_app` said the project had an app because its worktree had a `dev` script, but `look_at_page` refuses to start an app until a person saves a run command in `workspaces.json`. The designer was handed a tool that was guaranteed to fail.
2. **The agent was told to retry things that cannot succeed.** The role prompts said to use `look_at_page` for visual criteria, but not what to do when it fails or needs a person. The designer tried five paths, then the progress guard paused it before it could submit its review.
3. **A gate trusted old plan metadata instead of the change.** The Spec's `visual` list still sent the designer to review a commit that only added `apps/web/content/blog/blood-language.md`.
4. **"Failed" meant too many different things.** A missing library, a missing app command, a wrong test, a denied permission and a bad edit all became `failed: true`. The loop guard counted all of them the same way.

## 3. Part 1, built in 0.1.17

- `AgentPage.has_app` is true only when the app is already installing, starting or running, or when a person has saved a run command for the project. A `package.json` plan alone no longer exposes `look_at_page`.
- A failed look tells the agent plainly not to try that look or another path again, and the builder, reviewer and designer prompts say the same: say what could not be opened and decide from the change itself.
- A commit that changes only Markdown/documentation files skips the designer even if the old spec had a visual criterion. The reviewer still judges the change. The check uses the actual changed files against the base branch.
- Test commands that cannot start already pause once at Test (0.1.16), and a paused test command can be edited with a suggested content check.

## 4. Proposed next parts

1. **Give tool results an outcome kind.** `Ok`, `Refused` (permission or denial), `Unavailable` (no app, no package manager, missing service), `Failed` (the work or a command failed), `Interrupted`. The log keeps its existing fields plus a safe kind; the UI shows a quiet line for unavailable, a red line for failed, and the progress guard counts only `Failed`. A precondition failure can never pause a station as if the agent had done bad work.
2. **One capability source per tool.** Each station asks one function what tools are usable for this task, the workspace and the settings, and uses the same answer for the prompt, the tool list and the UI hint. `has_app` and `look_at_page` must never disagree again.
3. **Gates follow the actual change and the tools that exist.** Visual proof and the designer run only when the diff changes UI files (not Markdown, docs or data) and a page can be opened. A content task gets a content review; a code task gets tests; a UI task gets visual review.
4. **Budget context per model, not one number.** Use the provider's real context window with a reserve (as OpenCode and Pi do), compact before overflow, and keep a short measured tool/result history instead of letting all 50 global skill descriptions and every read file ride in every request.
5. **Follow the event/effect split for long work.** Station decisions stay in the log; app starts, page shots and preview runs stay effects after the log entry. Every stop, refusal and provider error settles its open tool step and subagent.

Each part gets tests that reproduce the failure from this task before changing behavior, and pictures of the task screen at 1360 x 860 and 1080 x 700.
