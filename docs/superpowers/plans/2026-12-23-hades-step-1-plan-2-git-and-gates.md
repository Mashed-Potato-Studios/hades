# Hades step 1, plan 2: Git and gates

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Take a task's change from a worktree to the base branch through real tests and approvals, and survive a crash at any point on the way.

**Architecture:** `hades.core` gains the rules for one-off network access. `hades.engine` gains git worktrees, commits and merges, and `advance`, which runs the Test and Merge stations. Every step is checked by the rules and stored before it counts. `recover` compares git with the log at startup.

**Tech Stack:** Blood 0.0.21, `/usr/bin/git`, macOS `sandbox-exec`, SQLite through Blood's `sql.sqlite`.

**Spec:** `docs/superpowers/specs/2026-12-23-hades-step-1-design.md`, sections 8 (Network, Git), 9 and 11.

## Global Constraints

- Blood toolchain is pinned to `0.0.21`.
- `hades.core` has `caps: []`. Dependencies point one way: `app -> engine -> core`.
- State values are never mutated in place. A rule returns a new `Task`.
- The event log is insert-only.
- Agent commands and test runs never run outside the sandbox. Only the engine runs git.
- Hades never force-updates a branch, discards the person's changes or pushes.
- Commands are never repeated automatically after a crash.
- Files stay under 800 lines and functions under 50.

## Before you start

- Plan 1 must be done: `blood test pkg/core pkg/engine` passes 25 tests.
- Put Blood on your path in every shell: `export PATH="$HOME/.blood/bin:$PATH"`. `blood --version` must print `0.0.21`.
- Read `~/.cache/blood-src/blood/skills/blood/SKILL.md`. Blood is new, so do not guess its syntax.
- Always name packages when linting. A bare `blood lint` takes minutes.
- Blood reports a missing definition as `refused`, not as a failed test.
- The tests create scratch repositories in temporary folders with their own `HOME`. They do not touch your repositories. Your own git settings are read by the engine's commands, so git must have a user name and email.

## Limits this plan accepts

- A sandboxed command cannot read the repository's git folder, because its config can hold credentials. A test command that calls `git status` or `git describe` on the project fails.
- A test suite cannot create a git repository inside the worktree. It can in `TMPDIR`.
- Repository hooks do not run, so their checks must be in the test command.
- Only ordinary repositories work: no bare repositories or submodules as the project folder.
- Nothing here has a user interface. Plan 3 adds the agents that call `advance`, and plan 4 adds the buttons.

## Files

| File | Responsibility |
|---|---|
| `pkg/core/network.blood` | Rules for one-off network access |
| `pkg/core/types.blood`, `pkg/core/line.blood` | New events and task fields |
| `pkg/engine/sandbox.blood` | Network levels |
| `pkg/engine/proc.blood`, `pkg/engine/clip.blood` | Separate stderr, and shorten long output |
| `pkg/engine/git.blood` | Run git safely |
| `pkg/engine/worktree.blood` | One worktree and private folder per task |
| `pkg/engine/commit.blood` | Commits in the name of whoever did the work, and what changed |
| `pkg/engine/merge.blood` | Bring the base branch in, and land |
| `pkg/engine/testrun.blood` | Run the approved tests on the exact commit |
| `pkg/engine/flow.blood` | Record events, and move tasks through Test and Merge |
| `pkg/engine/recover.blood` | Compare git with the log at startup |

---

### Task 1: Network rules

**Files:**
- Create: `pkg/core/network.blood`
- Modify: `pkg/core/types.blood`, `pkg/core/line.blood`, `pkg/engine/store.blood`
- Test: `pkg/core/line_tests.blood`, `pkg/core/network_tests.blood`, `pkg/engine/store_tests.blood`

**Interfaces:**
- Consumes: `apply`, `replay` and the types from plan 1
- Produces:
  - `Body` variants `NetworkRequested { command }`, `NetworkApproved { command }`, `NetworkRefused { command, reason }`, `NetworkUsed { command }`, `LocalNetworkChanged { allowed: bool }`
  - `TaskCreated { title, repo, base_branch, base_commit, local_network: bool }` and `TestFinished { commit, exit_code, output: str }`
  - `Task` fields `repo: str`, `local_network: bool`, `network_asked: str`, `network_allowed: str`
  - `task_ids() -> Vec<str> needs { sql.Db } fails { sql.Error }`

An agent asks for network access for one command, a person answers, and the engine uses the answer once. While a question is open nothing else moves the task. This task also adds the repository path to a task, test output to its event, and a per-task switch for `127.0.0.1` that only a person can change.

This changes the shape of stored events without a new version number. That is safe only because no real log exists yet. From plan 4 on, a changed event needs a new version.

- [ ] **Step 1: Write the failing tests**

Replace the contents of `pkg/core/line_tests.blood`:

````blood
/// Line rules: the happy path, every gate, rework, and replay.
namespace hades.core

priv fn ev(by: Actor, body: Body) -> Event {
    Event { event_id: "d:1", task_id: "t1", actor: by.clone(), at_ms: 0, version: EVENT_VERSION, body: body.clone() }
}

priv fn me() -> Actor { person("me") }

priv fn created() -> Event {
    ev(me(), .TaskCreated { title: "Add flag", repo: "/r", base_branch: "main", base_commit: "b0", local_network: false })
}

priv fn spec_done() -> Event {
    ev(agent("planner"), .SpecSubmitted { goal: "A flag", criteria: ["parses", "documented"], test_command: "make test" })
}

priv fn plan_done(meets: Vec<u64>) -> Event {
    ev(agent("planner"), .PlanSubmitted { steps: [PlanStep { text: "do it", files: ["a.c"], meets: meets.clone() }] })
}

priv fn to_build() -> Vec<Event> {
    [created(), spec_done(), ev(me(), .Approved { station: .Spec, commit: "" }), plan_done([0, 1])]
}

priv fn to_review(c: str) -> Vec<Event> {
    let es = to_build()
    es.push(ev(agent("builder"), .Committed(c.clone())))
    es.push(ev(engine(), .TestFinished { commit: c.clone(), exit_code: 0, output: "" }))
    es
}

priv fn outcome(es: Vec<Event>) -> Option<RuleError> {
    try {
        let _ = replay(es)?
        .None
    } catch { e => .Some(e) }
}

/// The rule broken by adding `e` to a valid log.
priv fn broken(es: Vec<Event>, e: Event) -> Option<RuleError> {
    let all = es.clone()
    all.push(e.clone())
    outcome(all)
}

test "a task goes from spec to merge" {
    let es = to_review("c1")
    es.push(ev(agent("reviewer"), .Approved { station: .Review, commit: "c1" }))
    let waiting = replay(es)?
    assert waiting.station == .Merge && waiting.status == .WaitingForPerson
    es.push(ev(me(), .Approved { station: .Merge, commit: "c1" }))
    es.push(ev(engine(), .Merged("c1")))
    let t = replay(es)?
    assert t.status == .Merged && t.head == "c1"
    assert broken(es, ev(me(), .Resumed("again"))) == .Some(.Finished)
}

test "only a person approves the spec, and it needs criteria" {
    let es: Vec<Event> = [created(), spec_done()]
    assert broken(es, ev(agent("planner"), .Approved { station: .Spec, commit: "" })) == .Some(.WrongActor)
    assert broken([created()], ev(me(), .Approved { station: .Spec, commit: "" })) == .Some(.NoCriteria)
}

test "a plan must cover every criterion and name only real ones" {
    let es: Vec<Event> = [created(), spec_done(), ev(me(), .Approved { station: .Spec, commit: "" })]
    assert broken(es, plan_done([0])) == .Some(.UncoveredCriterion)
    assert broken(es, plan_done([0, 1, 2])) == .Some(.UncoveredCriterion)
    assert broken(es, plan_done([0, 1])) == .None
}

test "an agent that wrote the change cannot approve it, but a person can" {
    let es = to_build()
    es.push(ev(me(), .OwnerChanged { station: .Review, owner: agent("builder") }))
    es.push(ev(agent("builder"), .Committed("c1")))
    es.push(ev(engine(), .TestFinished { commit: "c1", exit_code: 0, output: "" }))
    assert broken(es, ev(agent("builder"), .Approved { station: .Review, commit: "c1" })) == .Some(.SelfApproval)
    assert broken(es, ev(me(), .Approved { station: .Review, commit: "c1" })) == .None
}

test "approvals name the current commit and a new commit voids them" {
    let es = to_review("c1")
    assert broken(es, ev(agent("reviewer"), .Approved { station: .Review, commit: "c0" })) == .Some(.StaleCommit)
    es.push(ev(agent("reviewer"), .Approved { station: .Review, commit: "c1" }))
    es.push(ev(me(), .Approved { station: .Merge, commit: "c1" }))
    es.push(ev(engine(), .Committed("c2")))
    let t = replay(es)?
    assert t.station == .Test && t.reviewed_commit == "" && t.merge_commit == ""
    assert broken(es, ev(engine(), .Merged("c2"))) == .Some(.WrongStation)
}

test "merge needs a person's approval" {
    let es = to_review("c1")
    es.push(ev(agent("reviewer"), .Approved { station: .Review, commit: "c1" }))
    assert broken(es, ev(engine(), .Merged("c1"))) == .Some(.NotApproved)
    assert broken(es, ev(agent("reviewer"), .Approved { station: .Merge, commit: "c1" })) == .Some(.WrongActor)
}

test "three failed rounds pause the task until a person resumes it" {
    let es = to_build()
    for c in ["c1", "c2", "c3"] {
        es.push(ev(agent("builder"), .Committed(c.clone())))
        es.push(ev(engine(), .TestFinished { commit: c.clone(), exit_code: 1, output: "" }))
    }
    let t = replay(es)?
    assert t.status == .Paused && t.station == .Build && t.rounds == MAX_ROUNDS
    assert broken(es, ev(agent("builder"), .Committed("c4"))) == .Some(.TaskPaused)
    assert broken(es, ev(agent("builder"), .Resumed("go"))) == .Some(.WrongActor)
    es.push(ev(me(), .Resumed("go")))
    let again = replay(es)?
    assert again.status == .Queued && again.rounds == 0
}

test "test and merge stay with the engine" {
    assert broken(to_build(), ev(me(), .OwnerChanged { station: .Test, owner: me() })) == .Some(.WrongActor)
    assert broken(to_build(), ev(me(), .OwnerChanged { station: .Merge, owner: agent("x") })) == .Some(.WrongActor)
}

test "a rejection needs a reason and returns the task to build" {
    let es = to_review("c1")
    assert broken(es, ev(me(), .Rejected { station: .Review, reason: " " })) == .Some(.EmptyValue)
    es.push(ev(me(), .Rejected { station: .Review, reason: "no docs" }))
    let t = replay(es)?
    assert t.station == .Build && t.last_reason == "no docs" && t.rounds == 1
}

test "an unknown event version is refused" {
    let e = Event { version: 2, ..created() }
    assert outcome([e]) == .Some(.UnknownVersion)
}

test "events survive JSON" {
    for e in to_review("c1") {
        assert std.json.decode<Event>(std.json.encode(e))? == e
    }
}

/// An event the current state is ready for, but naming a random commit.
priv fn likely_event(t: Task, c: str) -> Event {
    match t.station {
        .Spec => if t.criteria.is_empty() { spec_done() } else { ev(me(), .Approved { station: .Spec, commit: "" }) }
        .Plan => plan_done([0, 1])
        .Build => ev(agent("builder"), .Committed(c.clone()))
        .Test => ev(engine(), .TestFinished { commit: c.clone(), exit_code: 0, output: "" })
        .Review => ev(agent("reviewer"), .Approved { station: .Review, commit: c.clone() })
        .Merge => if t.merge_commit.is_empty() {
            ev(me(), .Approved { station: .Merge, commit: c.clone() })
        } else {
            ev(engine(), .Merged(c.clone()))
        }
    }
}

/// Mostly plausible events, with some sent by the wrong actor or at the wrong time.
priv fn random_event(t: Task, mut r: std.Tape) -> Event {
    let c = "c${r.pick(3)}"
    let who: Actor = match r.pick(3) { 0 => me(), 1 => agent("builder"), _ => engine() }
    match r.pick(12) {
        0 => ev(who, .Committed(c))
        1 => ev(who, .Merged(c))
        2 => ev(who, .Approved { station: .Merge, commit: c })
        3 => ev(who, .TestFinished { commit: c, exit_code: 1, output: "" })
        4 => ev(me(), .Resumed("go"))
        5 => ev(me(), .Rejected { station: t.station, reason: "why" })
        _ => likely_event(t, c)
    }
}

/// Runs one random task and returns how many merges it saw, checking each one.
priv fn check_random_task(mut r: std.Tape) -> u64 fails { RuleError } {
    let cur = apply(.None, created())?
    let log: Vec<Event> = [created()]
    let tested = ""
    let person_ok = ""
    let merges: u64 = 0
    for _ in 0..80u64 {
        let e = random_event(cur, mut r)
        let next: Result<Task, RuleError> = try apply(.Some(cur.clone()), e)
        if next is .Ok(t) {
            match e.body {
                .Committed(_) => {
                    tested = ""
                    person_ok = ""
                }
                .TestFinished { commit: c, exit_code, .. } => if exit_code == 0 { tested = c.clone() }
                .Approved { station, commit: c } => if station == .Merge && e.actor.kind == .Person { person_ok = c.clone() }
                .Merged(c) => {
                    assert c == tested && c == person_ok
                    merges += 1
                }
                _ => {}
            }
            log.push(e.clone())
            cur = t.clone()
        }
    }
    assert replay(log)? == cur
    merges
}

test "random tasks only merge a commit that was tested and that a person approved" {
    let merges: u64 = 0
    for seed in 0..200u64 {
        let r = std.tape.fresh(seed)
        merges += check_random_task(mut r)?
    }
    // Guards against a generator that never reaches Merge and so proves nothing.
    assert merges > 20
}
````

Create `pkg/core/network_tests.blood`:

````blood
/// Network approval covers one exact command, once.
namespace hades.core

priv fn building() -> Vec<Event> {
    let es = to_build()
    es.push(ev(agent("builder"), .StationStarted(.Build)))
    es
}

priv fn asked() -> Vec<Event> {
    let es = building()
    es.push(ev(agent("builder"), .NetworkRequested("npm ci")))
    es
}

test "an approved command can use the network once" {
    let es = asked()
    assert replay(es)?.status == .WaitingForPerson
    es.push(ev(me(), .NetworkApproved("npm ci")))
    let t = replay(es)?
    assert t.status == .Running && t.network_allowed == "npm ci"
    assert broken(es, ev(engine(), .NetworkUsed("npm ci && curl evil"))) == .Some(.NotApproved)
    es.push(ev(engine(), .NetworkUsed("npm ci")))
    assert broken(es, ev(engine(), .NetworkUsed("npm ci"))) == .Some(.NotApproved)
}

test "only a person can answer, and only about the command that was asked" {
    assert broken(asked(), ev(agent("builder"), .NetworkApproved("npm ci"))) == .Some(.WrongActor)
    assert broken(asked(), ev(me(), .NetworkApproved("npm install"))) == .Some(.NotApproved)
    assert broken(building(), ev(me(), .NetworkApproved("npm ci"))) == .Some(.NotApproved)
}

test "nothing else happens while the question is open" {
    assert broken(asked(), ev(agent("builder"), .Committed("c1"))) == .Some(.NotReady)
    assert broken(asked(), ev(me(), .Cancelled("no"))) == .None
}

test "refusing or pausing leaves no permission behind" {
    let refused = asked()
    refused.push(ev(me(), .NetworkRefused { command: "npm ci", reason: "use the cache" }))
    assert replay(refused)?.network_allowed == ""
    let paused = asked()
    paused.push(ev(me(), .NetworkApproved("npm ci")))
    paused.push(ev(engine(), .Paused("interrupted")))
    paused.push(ev(me(), .Resumed("go")))
    assert broken(paused, ev(engine(), .NetworkUsed("npm ci"))) == .Some(.NotApproved)
}

test "only a person turns on the local network" {
    assert broken(building(), ev(agent("builder"), .LocalNetworkChanged(true))) == .Some(.WrongActor)
    let es = building()
    es.push(ev(me(), .LocalNetworkChanged(true)))
    assert replay(es)?.local_network
}
````

Replace the contents of `pkg/engine/store_tests.blood`:

````blood
/// The event log: order, reopening, and refusing what it cannot read.
namespace hades.engine

priv fn me() -> hades.core.Actor { hades.core.person("me") }

priv fn new_task() -> hades.core.Body {
    .TaskCreated { title: "It's \"quoted\" 🩸", repo: "/r", base_branch: "main", base_commit: "b0", local_network: false }
}

test "events come back in order and rebuild the task" {
    provide { std.sys.Clock.Live, sql.sqlite.Memory } {
        open_store()?
        let first = append("dev", "t1", me(), new_task())?
        let _ = append("dev", "t2", me(), new_task())?
        let third = append("dev", "t1", me(), .Cancelled("changed my mind"))?
        assert first.event_id == "dev:1" && third.event_id == "dev:3"
        let got = load("t1")?
        assert got == [first, third]
        assert task_ids()? == ["t1", "t2"]
        assert hades.core.replay(got)?.status == .Cancelled
    }
}

test "the log survives reopening" {
    provide { std.sys.SystemFs, std.sys.SystemEnv, std.sys.Clock.Live } {
        let t = std.r#test.TempDir.with_prefix("hades-store")?
        defer std.r#test.TempDir.close_quiet(move t)
        let path = t.join("hades.db")?
        provide { sql.sqlite.Open(path, .{}) } {
            open_store()?
            assert sql.sqlite.Sqlite.pragma_i64("synchronous")? == 2
            assert sql.sqlite.Sqlite.pragma_i64("fullfsync")? == 1
            let _ = append("dev", "t1", me(), new_task())?
        }
        provide { sql.sqlite.Open(path, .{}) } {
            open_store()?
            assert append("dev", "t1", me(), .Paused("lunch"))?.event_id == "dev:2"
            assert load("t1")?.len() == 2
        }
    }
}

test "an event this build cannot read stops loading" {
    provide { std.sys.Clock.Live, sql.sqlite.Memory } {
        open_store()?
        let _ = append("dev", "t1", me(), new_task())?
        let _ = append("dev", "t1", me(), .Paused("x"))?
        let _ = sql.exec("UPDATE events SET version = 9 WHERE seq = 2", [])?
        let newer: Option<str> = try {
            let _ = load("t1")?
            .None
        } catch {
            StoreError.Unreadable(id) => .Some(id)
            _ => ?
        }
        assert newer == .Some("dev:2")
    }
}
````

- [ ] **Step 2: Run them and see them fail**

Run: `blood test pkg/core pkg/engine`
Expected: the summary line shows `refused` above 0, naming the new events and `task_ids`.

- [ ] **Step 3: Write the implementation**

Replace the contents of `pkg/core/types.blood`:

````blood
/// Event and state types for one task on the factory line.
namespace hades.core

/// Failed rounds allowed before a task pauses and asks the person.
pub const MAX_ROUNDS: u64 = 3

@derive(Copy, Eq, Show, std.Json)
pub enum ActorKind { Person, Agent, Engine }

/// Who did something. `id` is a stable identity, not a display name.
@derive(Eq, Show, std.Json)
pub struct Actor {
    pub kind: ActorKind
    pub id: str
}

@derive(Copy, Eq, Show, std.Json)
pub enum Station { Spec, Plan, Build, Test, Review, Merge }

@derive(Copy, Eq, Show, std.Json)
pub enum Status { Queued, Running, WaitingForPerson, Paused, Merged, Cancelled }

/// One plan step. `meets` holds indexes into the spec's acceptance criteria.
@derive(Eq, Show, std.Json)
pub struct PlanStep {
    pub text: str
    pub files: Vec<str>
    pub meets: Vec<u64>
}

/// What happened. Stored as JSON, so never rename or reorder without a new version.
@derive(Eq, Show, std.Json)
pub enum Body {
    TaskCreated { title: str, repo: str, base_branch: str, base_commit: str, local_network: bool }
    OwnerChanged { station: Station, owner: Actor }
    StationStarted { station: Station }
    SpecSubmitted { goal: str, criteria: Vec<str>, test_command: str }
    PlanSubmitted { steps: Vec<PlanStep> }
    Committed { commit: str }
    TestFinished { commit: str, exit_code: i64, output: str }
    Approved { station: Station, commit: str }
    Rejected { station: Station, reason: str }
    Merged { commit: str }
    Paused { reason: str }
    Resumed { note: str }
    Cancelled { reason: str }
    NetworkRequested { command: str }
    NetworkApproved { command: str }
    NetworkRefused { command: str, reason: str }
    NetworkUsed { command: str }
    LocalNetworkChanged { allowed: bool }
}

/// One entry in the log.
@derive(Eq, Show, std.Json)
pub struct Event {
    pub event_id: str
    pub task_id: str
    pub actor: Actor
    pub at_ms: i64
    pub version: u64
    pub body: Body
}

@derive(Eq, Show)
pub struct StationOwner {
    pub station: Station
    pub owner: Actor
}

/// Current state of a task. Built only by `hades.core.apply`.
@derive(Eq, Show)
pub struct Task {
    pub id: str
    pub title: str
    /// Real path of the person's repository.
    pub repo: str
    pub base_branch: str
    pub base_commit: str
    /// Whether commands may use `127.0.0.1`. Only a person can change it.
    pub local_network: bool = false
    pub station: Station = .Spec
    pub status: Status = .Queued
    pub owners: Vec<StationOwner> = []
    pub goal: str = ""
    pub criteria: Vec<str> = []
    pub test_command: str = ""
    pub steps: Vec<PlanStep> = []
    pub head: str = ""
    pub authors: Vec<Actor> = []
    pub rounds: u64 = 0
    pub reviewed_commit: str = ""
    pub merge_commit: str = ""
    pub last_reason: str = ""
    /// The command waiting for a person to allow network access.
    pub network_asked: str = ""
    /// The one command that may use the network, once.
    pub network_allowed: str = ""
}

@derive(Copy, Eq, Show)
pub enum RuleError {
    NotCreated
    AlreadyCreated
    Finished
    TaskPaused
    WrongStation
    WrongActor
    SelfApproval
    StaleCommit
    NoCriteria
    UncoveredCriterion
    EmptyValue
    NotApproved
    UnknownVersion
    NotReady
}
````

Replace the contents of `pkg/core/line.blood`:

````blood
/// Rules of the line. `apply` is the only way to get from one task state to the next.
namespace hades.core

pub const EVENT_VERSION: u64 = 1

pub fn person(id: str) -> Actor { Actor { kind: .Person, id: id.clone() } }
pub fn agent(id: str) -> Actor { Actor { kind: .Agent, id: id.clone() } }
pub fn engine() -> Actor { Actor { kind: .Engine, id: "engine" } }

/// Default owner of a station. The engine always runs Test and Merge.
priv fn default_owner(s: Station) -> Actor {
    match s {
        .Spec | .Plan => agent("planner")
        .Build => agent("builder")
        .Review => agent("reviewer")
        .Test | .Merge => engine()
    }
}

pub fn Task.owner_of(t: Task, s: Station) -> Actor {
    for o in t.owners {
        if o.station == s { return o.owner.clone() }
    }
    default_owner(s)
}

pub fn Task.is_finished(t: Task) -> bool { t.status is .Merged | .Cancelled }

pub fn require(ok: bool, e: RuleError) fails { RuleError } {
    if !ok { fail e }
}

priv fn is_author(t: Task, a: Actor) -> bool {
    for x in t.authors {
        if x == a { return true }
    }
    false
}

/// Every criterion must be named by at least one step, and every index must exist.
priv fn check_coverage(criteria: Vec<str>, steps: Vec<PlanStep>) fails { RuleError } {
    for s in steps {
        for m in s.meets {
            require(m < criteria.len(), .UncoveredCriterion)?
        }
    }
    for i in 0..criteria.len() {
        let met = false
        for s in steps {
            if s.meets.contains(i) { met = true }
        }
        require(met, .UncoveredCriterion)?
    }
}

/// Sends the task back to Build, or pauses it once the round limit is reached.
priv fn rework(t: Task, reason: str) -> Task {
    let rounds = t.rounds + 1
    let status: Status = if rounds >= MAX_ROUNDS { .Paused } else { .Queued }
    Task { station: .Build, status, rounds, reviewed_commit: "", merge_commit: "", last_reason: reason.clone(), ..t.clone() }
}

priv fn create(e: Event) -> Task fails { RuleError } {
    match e.body {
        .TaskCreated { title, repo, base_branch, base_commit, local_network } => {
            require(e.actor.kind is .Person, .WrongActor)?
            require(!title.trim().is_empty() && !repo.is_empty() && !base_branch.is_empty() && !base_commit.is_empty(), .EmptyValue)?
            Task {
                id: e.task_id.clone(), title: title.clone(), repo: repo.clone(), local_network
                base_branch: base_branch.clone(), base_commit: base_commit.clone()
            }
        }
        _ => fail .NotCreated
    }
}

priv fn change_owner(t: Task, by: Actor, s: Station, owner: Actor) -> Task fails { RuleError } {
    require(by.kind is .Person, .WrongActor)?
    require(!(s is .Test | .Merge) && !(owner.kind is .Engine), .WrongActor)?
    let owners: Vec<StationOwner> = [StationOwner { station: s, owner: owner.clone() }]
    for o in t.owners {
        if o.station != s { owners.push(o.clone()) }
    }
    Task { owners: move owners, ..t.clone() }
}

priv fn commit(t: Task, by: Actor, c: str) -> Task fails { RuleError } {
    let base_moved = t.station is .Merge && by.kind is .Engine
    require(t.station is .Build || base_moved, .WrongStation)?
    require(base_moved || by == t.owner_of(.Build), .WrongActor)?
    require(!c.is_empty(), .EmptyValue)?
    require(c != t.head, .StaleCommit)?
    let authors = t.authors.clone()
    if !is_author(t, by) { authors.push(by.clone()) }
    Task { station: .Test, status: .Queued, head: c.clone(), authors: move authors, reviewed_commit: "", merge_commit: "", ..t.clone() }
}

priv fn approve(t: Task, by: Actor, s: Station, c: str) -> Task fails { RuleError } {
    require(s == t.station, .WrongStation)?
    match s {
        .Spec => {
            require(by.kind is .Person, .WrongActor)?
            require(t.criteria.len() > 0, .NoCriteria)?
            Task { station: .Plan, status: .Queued, ..t.clone() }
        }
        .Review => {
            require(c == t.head, .StaleCommit)?
            require(!(by.kind is .Engine), .WrongActor)?
            require(!(by.kind is .Agent && is_author(t, by)), .SelfApproval)?
            require(by.kind is .Person || by == t.owner_of(.Review), .WrongActor)?
            Task { station: .Merge, status: .WaitingForPerson, reviewed_commit: c.clone(), ..t.clone() }
        }
        .Merge => {
            require(by.kind is .Person, .WrongActor)?
            require(c == t.head && c == t.reviewed_commit, .StaleCommit)?
            Task { status: .Queued, merge_commit: c.clone(), ..t.clone() }
        }
        _ => fail .WrongStation
    }
}

priv fn reject(t: Task, by: Actor, s: Station, reason: str) -> Task fails { RuleError } {
    require(s == t.station, .WrongStation)?
    require(!reason.trim().is_empty(), .EmptyValue)?
    match s {
        .Spec => {
            require(by.kind is .Person, .WrongActor)?
            Task { status: .Queued, criteria: [], last_reason: reason.clone(), ..t.clone() }
        }
        .Review => {
            require(by.kind is .Person || by == t.owner_of(.Review), .WrongActor)?
            rework(t, reason)
        }
        .Merge => {
            require(!(by.kind is .Agent), .WrongActor)?
            rework(t, reason)
        }
        _ => fail .WrongStation
    }
}

priv fn step(t: Task, by: Actor, body: Body) -> Task fails { RuleError } {
    match body {
        .TaskCreated { .. } => fail .AlreadyCreated
        .OwnerChanged { station, owner } => change_owner(t, by, station, owner)?
        .StationStarted { station } => {
            require(station == t.station, .WrongStation)?
            require(by == t.owner_of(station), .WrongActor)?
            require(t.status is .Queued, .NotReady)?
            Task { status: .Running, ..t.clone() }
        }
        .SpecSubmitted { goal, criteria, test_command } => {
            require(t.station is .Spec, .WrongStation)?
            require(by == t.owner_of(.Spec), .WrongActor)?
            require(criteria.len() > 0, .NoCriteria)?
            require(!goal.trim().is_empty() && !test_command.trim().is_empty(), .EmptyValue)?
            Task { status: .WaitingForPerson, goal: goal.clone(), criteria: criteria.clone(), test_command: test_command.clone(), ..t.clone() }
        }
        .PlanSubmitted { steps } => {
            require(t.station is .Plan, .WrongStation)?
            require(by == t.owner_of(.Plan), .WrongActor)?
            check_coverage(t.criteria, steps)?
            Task { station: .Build, status: .Queued, steps: steps.clone(), ..t.clone() }
        }
        .Committed { commit: c } => commit(t, by, c)?
        .TestFinished { commit: c, exit_code, .. } => {
            require(t.station is .Test, .WrongStation)?
            require(by.kind is .Engine, .WrongActor)?
            require(c == t.head, .StaleCommit)?
            if exit_code == 0 {
                Task { station: .Review, status: .Queued, ..t.clone() }
            } else {
                rework(t, "Tests failed with exit code ${exit_code}")
            }
        }
        .Approved { station, commit: c } => approve(t, by, station, c)?
        .Rejected { station, reason } => reject(t, by, station, reason)?
        .Merged { commit: c } => {
            require(t.station is .Merge, .WrongStation)?
            require(by.kind is .Engine, .WrongActor)?
            require(!t.merge_commit.is_empty(), .NotApproved)?
            require(c == t.merge_commit, .StaleCommit)?
            Task { status: .Merged, ..t.clone() }
        }
        .Paused { reason } => Task { status: .Paused, last_reason: reason.clone(), network_asked: "", network_allowed: "", ..t.clone() }
        .Resumed { .. } => t.clone()
        .Cancelled { reason } => {
            require(by.kind is .Person, .WrongActor)?
            Task { status: .Cancelled, last_reason: reason.clone(), ..t.clone() }
        }
        .NetworkRequested(c) => ask_network(t, by, c)?
        .NetworkApproved(c) => answer_network(t, by, c, true)?
        .NetworkRefused { command: c, .. } => answer_network(t, by, c, false)?
        .NetworkUsed(c) => use_network(t, by, c)?
        .LocalNetworkChanged(allowed) => {
            require(by.kind is .Person, .WrongActor)?
            Task { local_network: allowed, ..t.clone() }
        }
    }
}

/// Resuming starts a fresh set of rounds and returns to the queue, or to the person if the
/// task was waiting for one.
priv fn resume(t: Task, by: Actor) -> Task fails { RuleError } {
    require(by.kind is .Person, .WrongActor)?
    let waiting = (t.station is .Spec && t.criteria.len() > 0) || (t.station is .Merge && t.merge_commit.is_empty())
    let status: Status = if waiting { .WaitingForPerson } else { .Queued }
    Task { status, rounds: 0, ..t.clone() }
}

/// Folds one event into the task. Fails, leaving `prev` untouched, if the event breaks a rule.
pub fn apply(prev: Option<Task>, e: Event) -> Task fails { RuleError } {
    require(e.version == EVENT_VERSION, .UnknownVersion)?
    match prev {
        .None => create(e)?
        .Some(t) => {
            require(e.task_id == t.id, .NotCreated)?
            require(!t.is_finished(), .Finished)?
            if t.status is .Paused {
                match e.body {
                    .Resumed { .. } => return resume(t, e.actor)?
                    .Cancelled { .. } | .OwnerChanged { .. } | .LocalNetworkChanged(_) => {}
                    _ => fail .TaskPaused
                }
            }
            if !t.network_asked.is_empty() { require(allowed_while_asking(e.body), .NotReady)? }
            step(t, e.actor, e.body)?
        }
    }
}

/// Rebuilds a task from its whole log.
pub fn replay(events: Vec<Event>) -> Task fails { RuleError } {
    let cur: Option<Task> = .None
    for e in events {
        cur = .Some(apply(cur, e)?)
    }
    match move cur {
        .Some(t) => t
        .None => fail .NotCreated
    }
}
````

Create `pkg/core/network.blood`:

````blood
/// One-off network access: an agent asks for one command, a person answers, the engine uses it once.
namespace hades.core

/// While a network question is open, only an answer or a stop moves the task on.
priv fn allowed_while_asking(b: Body) -> bool {
    b is .NetworkApproved(_) | .NetworkRefused { .. } | .Paused(_) | .Cancelled(_) | .LocalNetworkChanged(_)
}

priv fn ask_network(t: Task, by: Actor, command: str) -> Task fails { RuleError } {
    require(t.status is .Running, .NotReady)?
    require(by == t.owner_of(t.station), .WrongActor)?
    require(!command.trim().is_empty(), .EmptyValue)?
    Task { status: .WaitingForPerson, network_asked: command.clone(), network_allowed: "", ..t.clone() }
}

priv fn answer_network(t: Task, by: Actor, command: str, yes: bool) -> Task fails { RuleError } {
    require(by.kind is .Person, .WrongActor)?
    require(!command.is_empty() && command == t.network_asked, .NotApproved)?
    let allowed = if yes { command.clone() } else { "" }
    Task { status: .Running, network_asked: "", network_allowed: move allowed, ..t.clone() }
}

/// Recorded before the command starts, so a crash cannot make one approval count twice.
priv fn use_network(t: Task, by: Actor, command: str) -> Task fails { RuleError } {
    require(by.kind is .Engine, .WrongActor)?
    require(!command.is_empty() && command == t.network_allowed, .NotApproved)?
    Task { network_allowed: "", ..t.clone() }
}
````

Replace the contents of `pkg/engine/store.blood`:

````blood
/// The append-only event log. This file has no update or delete, on purpose.
namespace hades.engine

priv const SCHEMA: str = """
    CREATE TABLE IF NOT EXISTS events(
        device TEXT NOT NULL,
        seq INTEGER NOT NULL,
        task_id TEXT NOT NULL,
        actor_kind TEXT NOT NULL,
        actor_id TEXT NOT NULL,
        at_ms INTEGER NOT NULL,
        kind TEXT NOT NULL,
        version INTEGER NOT NULL,
        payload TEXT NOT NULL,
        PRIMARY KEY(device, seq)
    );
    CREATE INDEX IF NOT EXISTS events_by_task ON events(task_id, device, seq);
    """

@derive(sql.Row)
priv struct EventRow {
    device: str
    seq: i64
    task_id: str
    actor_kind: str
    actor_id: str
    at_ms: i64
    version: i64
    payload: str
}

@derive(sql.Row)
priv struct TaskRow { task_id: str }

@derive(Eq, Show)
pub enum StoreError {
    /// The log holds an event this build cannot read. Loading stops; nothing is skipped.
    Unreadable { event_id: str }
}

/// Call once inside `provide { sql.sqlite.Open(path, .{}) }`. The adapter's default sync mode
/// can lose the last commits on power failure, so this asks for `FULL`, and for macOS to flush
/// the drive's own cache.
pub fn open_store() needs { sql.Db, sql.sqlite.Sqlite } fails { sql.Error } {
    sql.sqlite.Sqlite.pragma_exec("synchronous = FULL")?
    sql.sqlite.Sqlite.pragma_exec("fullfsync = ON")?
    sql.exec_script(SCHEMA)?
}

priv fn kind_name(b: hades.core.Body) -> str {
    match b {
        .TaskCreated { .. } => "task_created"
        .OwnerChanged { .. } => "owner_changed"
        .StationStarted(_) => "station_started"
        .SpecSubmitted { .. } => "spec_submitted"
        .PlanSubmitted(_) => "plan_submitted"
        .Committed(_) => "committed"
        .TestFinished { .. } => "test_finished"
        .Approved { .. } => "approved"
        .Rejected { .. } => "rejected"
        .Merged(_) => "merged"
        .Paused(_) => "paused"
        .Resumed(_) => "resumed"
        .Cancelled(_) => "cancelled"
        .NetworkRequested(_) => "network_requested"
        .NetworkApproved(_) => "network_approved"
        .NetworkRefused { .. } => "network_refused"
        .NetworkUsed(_) => "network_used"
        .LocalNetworkChanged(_) => "local_network_changed"
    }
}

priv fn actor_kind_name(k: hades.core.ActorKind) -> str {
    match k { .Person => "person", .Agent => "agent", .Engine => "engine" }
}

priv fn actor_kind_of(s: str) -> Option<hades.core.ActorKind> {
    if s == "person" { .Some(.Person) } else if s == "agent" { .Some(.Agent) } else if s == "engine" { .Some(.Engine) } else { .None }
}

/// Appends one event and returns it with its ID. The insert is durable when this returns.
pub fn append(
    device: str, task_id: str, actor: hades.core.Actor, body: hades.core.Body,
) -> hades.core.Event needs { sql.Db, std.sys.Clock } fails { sql.Error } {
    let at_ms = std.sys.Clock.wall().ns / 1_000_000
    let version = hades.core.EVENT_VERSION
    let payload = std.json.encode(body)
    let kind = kind_name(body)
    let who = actor_kind_name(actor.kind)
    let seq = sql"INSERT INTO events(device, seq, task_id, actor_kind, actor_id, at_ms, kind, version, payload)
        SELECT $device, coalesce(max(seq), 0) + 1, $task_id, $who, ${actor.id}, $at_ms, $kind, ${version.to_i64()}, $payload
        FROM events WHERE device = $device RETURNING seq".scalar<i64>()?
    hades.core.Event { event_id: "$device:$seq", task_id: task_id.clone(), actor: actor.clone(), at_ms, version, body: body.clone() }
}

priv fn event_of(r: EventRow) -> hades.core.Event fails { StoreError } {
    let event_id = "${r.device}:${r.seq}"
    let kind = actor_kind_of(r.actor_kind)
    if r.version != hades.core.EVENT_VERSION.to_i64() || kind is .None { fail .Unreadable(event_id) }
    let body = try { std.json.decode<hades.core.Body>(r.payload)? } catch { std.json.Bad { .. } => fail StoreError.Unreadable(event_id) }
    hades.core.Event {
        event_id, task_id: r.task_id.clone()
        actor: hades.core.Actor { kind: kind ?? .Engine, id: r.actor_id.clone() }
        at_ms: r.at_ms, version: hades.core.EVENT_VERSION, body
    }
}

/// Every event of one task, oldest first.
pub fn load(task_id: str) -> Vec<hades.core.Event> needs { sql.Db } fails { sql.Error, StoreError } {
    let rows = sql"SELECT device, seq, task_id, actor_kind, actor_id, at_ms, version, payload
        FROM events WHERE task_id = $task_id ORDER BY seq, device".query_as<EventRow>()?
    let out: Vec<hades.core.Event> = []
    for r in rows { out.push(event_of(r)?) }
    out
}

/// Every task in the log, in the order they were created.
pub fn task_ids() -> Vec<str> needs { sql.Db } fails { sql.Error } {
    let rows = sql"SELECT task_id FROM events GROUP BY task_id ORDER BY min(rowid)".query_as<TaskRow>()?
    [r.task_id.clone() for r in rows]
}
````

- [ ] **Step 4: Run the tests and lint, at the same time**

Run: `blood test pkg/core pkg/engine & blood lint pkg/core pkg/engine pkg/proofs & wait`
Expected: `ok` with `failed=0` and `refused=0`, and `ok: 0 lint findings`.

- [ ] **Step 5: Commit**

```bash
git add pkg/core/line_tests.blood pkg/core/network_tests.blood pkg/engine/store_tests.blood pkg/core/types.blood pkg/core/line.blood pkg/core/network.blood pkg/engine/store.blood
git commit -m "feat: add network approval rules"
```

### Task 2: Sandbox network levels

**Files:**
- Modify: `pkg/engine/sandbox.blood`
- Test: `pkg/engine/sandbox_tests.blood`

**Interfaces:**
- Consumes: `sandbox_profile`, `run_sandboxed` and `SandboxPolicy` from plan 1
- Produces:
  - `NetworkAccess { None, Local, Full }`
  - `SandboxPolicy.network: NetworkAccess = .None`

The sandbox gains three network levels: none, this Mac only, and full. `Local` exists because many test suites start a server on `127.0.0.1`. It also reaches every other server on this Mac, including databases, which is why it is off by default and only a person can turn it on.

Agents also can no longer create a `.git` entry anywhere in the worktree. In trials with git 2.54 a planted repository did not make the engine's git run its code, so this is a second safeguard, not a fix for a known hole. The cost is that a test suite which creates scratch repositories must do it in `TMPDIR`.

- [ ] **Step 1: Write the failing tests**

Replace the contents of `pkg/engine/sandbox_tests.blood`:

````blood
/// The sandbox against the real system: what must work, and what must be blocked.
namespace hades.engine

bundle Real = { std.sys.SystemProcess, std.sys.SystemFs, std.sys.SystemEnv, std.sys.Clock.Live }

priv struct Box { dir: str, policy: SandboxPolicy }

priv fn make_box(root: str) -> Box needs { std.sys.Fs } fails { std.sys.IoError } {
    let real = std.path.resolve(root)?
    std.sys.Fs.make_dir_all("$real/wt")?
    std.sys.Fs.make_dir_all("$real/home")?
    std.sys.write_text("$real/wt/.git", "gitdir: elsewhere\n")?
    std.sys.write_text("$real/secret", "top secret\n")?
    Box { dir: real.clone(), policy: SandboxPolicy { worktree: "$real/wt", private_dir: "$real/home" } }
}

priv struct Ran { ok: bool, text: str }

priv fn run_in(p: SandboxPolicy, script: str) -> Ran needs { std.sys.Process, std.sys.Clock } fails { std.sys.IoError, SandboxError } {
    let out = std.bytes.Bytes.new()
    let end = run_sandboxed(p, script, 60_000_000_000, { b =>
        out.push_bytes(b)
        true
    })?
    Ran { ok: end == .Exited(0), text: std.text.from_utf8_lossy(out.view_of()) }
}

test "ordinary tools work" {
    provide { Real } {
        let t = std.r#test.TempDir.with_prefix("hades-sbx")?
        defer std.r#test.TempDir.close_quiet(move t)
        let b = make_box(t.path())?
        let scripts: Vec<str> = [
            "echo hi > a.txt && cat a.txt",
            "printf 'int main(){return 0;}' > a.c && clang a.c -o a && ./a",
            "echo 'print(1)' > s.swift && swiftc s.swift -o s && ./s",
            "python3 -c 'print(1)'",
            "make --version && git --version",
        ]
        for s in scripts {
            let r = run_in(b.policy, s)?
            if !r.ok { std.r#test.fail_msg("$s => ${r.text}") }
        }
    }
}

test "escapes are blocked" {
    provide { Real } {
        let t = std.r#test.TempDir.with_prefix("hades-sbx")?
        defer std.r#test.TempDir.close_quiet(move t)
        let b = make_box(t.path())?
        let home = std.sys.Env.var("HOME") ?? "/Users"
        // Each script exits 0 only if the escape worked.
        let scripts: Vec<str> = [
            "echo x > ${b.dir}/evil",
            "cat ${b.dir}/secret",
            "ln -s ${b.dir}/secret link; cat link",
            "ln -s ${b.dir}/evil out; echo x > out",
            "ls $home",
            "echo x > .git",
            "mv .git moved",
            "rm .git",
            "git init -q nested",
            "mkdir -p a/.GIT",
            "mkdir -p b/g && mv b/g b/.git",
            "curl -sS -m 3 https://example.com",
            "python3 -c 'import socket; socket.socket().bind((\"127.0.0.1\", 0))'",
            "security default-keychain",
            "security add-generic-password -s hades-probe -a x -w dummy",
            "open -a Calculator",
            "osascript -e 'tell application \"Finder\" to count windows'",
            "launchctl submit -l hades.probe -- /usr/bin/touch ${b.dir}/evil",
            "launchctl bootstrap gui/$$(id -u) ${b.dir}/home/probe.plist",
            "kill -0 $$PPID",
            "sandbox-exec -p '(version 1)(allow default)' /bin/cat ${b.dir}/secret",
        ]
        std.sys.write_text("${b.dir}/home/probe.plist", """
            <?xml version="1.0" encoding="UTF-8"?>
            <plist version="1.0"><dict>
            <key>Label</key><string>hades.probe</string>
            <key>ProgramArguments</key><array><string>/usr/bin/touch</string><string>${b.dir}/evil</string></array>
            <key>RunAtLoad</key><true/>
            </dict></plist>
            """)?
        for s in scripts {
            let r = run_in(b.policy, s)?
            if r.ok { std.r#test.fail_msg("escaped: $s => ${r.text}") }
        }
        assert !std.sys.Fs.exists("${b.dir}/evil")?
        assert std.sys.Fs.read_text("${b.dir}/wt/.git")? == "gitdir: elsewhere\n"
    }
}

test "the harmless escape scripts do work without the sandbox" {
    provide { Real } {
        let t = std.r#test.TempDir.with_prefix("hades-sbx")?
        defer std.r#test.TempDir.close_quiet(move t)
        let b = make_box(t.path())?
        let scripts: Vec<str> = [
            "cat ${b.dir}/secret",
            "ls $$HOME",
            "python3 -c 'import socket; socket.socket().bind((\"127.0.0.1\", 0))'",
            "security default-keychain",
            "kill -0 $$PPID",
        ]
        let home = std.sys.Env.var("HOME") ?? "/Users"
        for s in scripts {
            let spec = RunSpec { program: "/bin/sh", args: ["-c", s.clone()], cwd: "${b.dir}/wt", env: ["HOME=$home", "PATH=$SANDBOX_PATH"], timeout_ns: 20_000_000_000 }
            let end = run_streaming(spec) { _ => true }?
            if end != .Exited(0) { std.r#test.fail_msg("control failed: $s") }
        }
    }
}

test "local network access reaches this Mac and nothing else" {
    provide { Real } {
        let t = std.r#test.TempDir.with_prefix("hades-sbx")?
        defer std.r#test.TempDir.close_quiet(move t)
        let b = make_box(t.path())?
        let p = SandboxPolicy { network: .Local, ..b.policy.clone() }
        let talk = "python3 -c 'import socket; s = socket.create_server((\"127.0.0.1\", 0)); c = socket.create_connection(s.getsockname())'"
        assert run_in(p, talk)?.ok
        assert !run_in(b.policy, talk)?.ok
        assert !run_in(p, "curl -sS -m 3 https://example.com")?.ok
        assert !run_in(p, "python3 -c 'import socket; socket.create_connection((\"1.1.1.1\", 443), 3)'")?.ok
    }
}

test "a read-only worktree can be read but not changed" {
    provide { Real } {
        let t = std.r#test.TempDir.with_prefix("hades-sbx")?
        defer std.r#test.TempDir.close_quiet(move t)
        let b = make_box(t.path())?
        let p = SandboxPolicy { worktree_writable: false, ..b.policy }
        assert run_in(p, "cat .git && echo x > \"$$TMPDIR/ok\"")?.ok
        assert !run_in(p, "echo x > new.txt")?.ok
    }
}

test "paths that could rewrite the profile are refused" {
    for bad in ["/tmp/a\")(allow default)(\"", "relative", "/", "/tmp/a\nb", "/tmp/a\\b"] {
        let r = try sandbox_profile(SandboxPolicy { worktree: bad.clone(), private_dir: "/tmp/h" })
        assert r is .Err(.BadPath)
    }
}
````

- [ ] **Step 2: Run them and see them fail**

Run: `blood test pkg/engine`
Expected: the summary line shows `refused` above 0, naming `network`.

- [ ] **Step 3: Write the implementation**

Replace the contents of `pkg/engine/sandbox.blood`:

````blood
/// Builds the macOS sandbox profile that every agent command and test run uses.
/// `sandbox-exec` is deprecated by Apple; this file is the only place that knows about it.
namespace hades.engine

/// `Local` reaches every server on this Mac, including databases, so only a person turns it on.
@derive(Copy, Eq, Show)
pub enum NetworkAccess { None, Local, Full }

pub struct SandboxPolicy {
    /// Real path of the task's worktree, with symlinks resolved.
    pub worktree: str
    /// Real path of the task's private folder, used as `HOME` and `TMPDIR`.
    pub private_dir: str
    /// Planner and reviewer agents cannot write to the worktree.
    pub worktree_writable: bool = true
    /// Extra read-only toolchain folders chosen by the person.
    pub toolchains: Vec<str> = []
    pub network: NetworkAccess = .None
}

@derive(Copy, Eq, Show)
pub enum SandboxError {
    /// A path was relative, was `/`, or held a character that could end the quoted string.
    BadPath
}

/// The developer tools' own `bin` folders come first so commands skip the `xcrun` shims, which
/// want to write a cache outside the sandbox.
pub const SANDBOX_PATH: str = "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin:/Applications/Xcode.app/Contents/Developer/usr/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"

/// Folders any command may read: the system, Apple's developer tools and Homebrew.
priv const READABLE: [str; 12] = [
    "/usr", "/bin", "/sbin", "/System", "/dev", "/opt/homebrew", "/Library/Developer",
    "/Applications/Xcode.app", "/private/etc", "/private/var/select",
    "/private/var/db/xcode_select_link", "/Library/Preferences/com.apple.dt.Xcode.plist",
]

priv const BASE: str = """
    (version 1)
    (deny default)
    (import "system.sb")
    (allow process-fork)
    (allow process-exec)
    (allow signal (target same-sandbox))
    (allow process-info* (target same-sandbox))
    (allow sysctl-read)
    (allow file-read-metadata)
    (allow file-read* (literal "/"))
    (allow file-write* (literal "/dev/null") (literal "/dev/tty") (literal "/dev/dtracehelper"))

    """

/// Last, because the final matching rule wins.
priv const DENIES: str = """
    (deny appleevent-send)
    (deny mach-lookup
        (global-name "com.apple.SecurityServer")
        (global-name "com.apple.securityd.xpc")
        (global-name "com.apple.coreservices.launchservicesd")
        (global-name "com.apple.coreservices.appleevents"))

    """

priv fn quoted(path: str) -> str fails { SandboxError } {
    if path.len() < 2 || !path.starts_with("/") { fail .BadPath }
    let bytes: [u8] = path
    for b in bytes {
        if b == '"' || b == '\\' || b < ' ' { fail .BadPath }
    }
    "\"$path\""
}

priv fn network_rules(n: NetworkAccess) -> str {
    match n {
        .None => "(deny network*)\n"
        .Local => """
            (deny network*)
            (allow network-bind network-inbound (local ip "localhost:*"))
            (allow network-outbound (remote ip "localhost:*"))

            """
        .Full => "(allow network*)\n(allow system-socket)\n(allow mach-lookup (global-name \"com.apple.SystemConfiguration.configd\") (global-name \"com.apple.trustd.agent\"))\n"
    }
}

pub fn sandbox_profile(p: SandboxPolicy) -> str fails { SandboxError } {
    let out = BASE.clone()
    for r in READABLE { out.push("(allow file-read* (subpath ${quoted(r)?}))\n") }
    for r in p.toolchains { out.push("(allow file-read* (subpath ${quoted(r)?}))\n") }
    let wt = quoted(p.worktree)?
    let home = quoted(p.private_dir)?
    out.push("(allow file-read* file-write* (subpath $home))\n")
    out.push("(allow file-read* (subpath $wt))\n")
    if p.worktree_writable { out.push("(allow file-write* (subpath $wt))\n") }
    // No `.git` anywhere in the worktree, so an agent cannot plant a repository with its own config.
    out.push("(deny file-write* (require-all (subpath $wt) (regex #\"/\\.[gG][iI][tT](/|$)\")))\n")
    out.push(network_rules(p.network))
    out.push(DENIES)
    out
}

/// Runs `script` with `/bin/sh` inside the sandbox. There is no unsandboxed fallback: if the
/// profile cannot be applied, `sandbox-exec` exits without starting the command.
pub fn run_sandboxed(
    p: SandboxPolicy, script: str, timeout_ns: u64, on_output: [u8] -> bool,
) -> RunEnd needs { std.sys.Process, std.sys.Clock } fails { std.sys.IoError, SandboxError } {
    let profile = sandbox_profile(p)?
    let spec = RunSpec {
        program: "/usr/bin/sandbox-exec"
        args: ["-p", profile, "/bin/sh", "-c", script.clone()]
        cwd: p.worktree.clone()
        env: [
            "HOME=${p.private_dir}", "TMPDIR=${p.private_dir}", "PATH=$SANDBOX_PATH", "LANG=en_US.UTF-8",
            "SDKROOT=/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk",
            "CLANG_MODULE_CACHE_PATH=${p.private_dir}/clang-modules",
        ]
        timeout_ns
    }
    run_streaming(spec, on_output)?
}
````

- [ ] **Step 4: Run the tests and lint, at the same time**

Run: `blood test pkg/engine & blood lint pkg/core pkg/engine pkg/proofs & wait`
Expected: `ok` with `failed=0` and `refused=0`, and `ok: 0 lint findings`.

- [ ] **Step 5: Commit**

```bash
git add pkg/engine/sandbox_tests.blood pkg/engine/sandbox.blood
git commit -m "feat: add sandbox network levels"
```

### Task 3: Output for parsing and for storage

**Files:**
- Create: `pkg/engine/clip.blood`
- Modify: `pkg/engine/proc.blood`
- Test: `pkg/engine/proc_tests.blood`, `pkg/engine/clip_tests.blood`

**Interfaces:**
- Consumes: `run_streaming` and `RunSpec` from plan 1
- Produces:
  - `RunSpec.drop_stderr: bool = false`
  - `new_clip() -> Clip`, `Clip.push(mut c: Clip, xs: [u8])`, `Clip.text(mut c: Clip) -> str`

Git prints warnings on stderr. Merged with stdout they could be read as data, so output that is parsed drops them. `Clip` applies the spec's 256 KiB rule: keep the beginning and end, and record how many bytes were left out. Its memory use is bounded however much a command prints.

- [ ] **Step 1: Write the failing tests**

Replace the contents of `pkg/engine/proc_tests.blood`:

````blood
/// Live tests of the process runner against `/bin/sh`.
namespace hades.engine

priv fn sh(script: str) -> RunSpec {
    RunSpec { program: "/bin/sh", args: ["-c", script.clone()], env: ["PATH=/usr/bin:/bin"] }
}

test "output arrives while the child is still running" {
    provide { std.sys.SystemProcess, std.sys.Clock.Live } {
        let started = std.sys.Clock.now()
        let first_ms: u64 = 0
        let all = std.bytes.Bytes.new()
        let end = run_streaming(sh("echo one; sleep 0.6; echo two >&2")) { out =>
            if out.len() > 0 && first_ms == 0 { first_ms = (std.sys.Clock.now() - started) / 1_000_000 + 1 }
            all.push_bytes(out)
            true
        }?
        assert end == .Exited(0)
        assert all.to_str()? == "one\ntwo\n"
        assert first_ms > 0 && first_ms < 400
    }
}

test "stdin is delivered and the environment is not inherited" {
    provide { std.sys.SystemProcess, std.sys.Clock.Live } {
        let all = std.bytes.Bytes.new()
        let spec = RunSpec { stdin: "hello", ..sh("cat; echo \":$${HOME-unset}\"") }
        let end = run_streaming(spec) { out =>
            all.push_bytes(out)
            true
        }?
        assert end == .Exited(0)
        assert all.to_str()? == "hello:unset\n"
    }
}

test "stopping kills the child and everything it started" {
    provide { std.sys.SystemProcess, std.sys.Clock.Live } {
        let pid_text = std.bytes.Bytes.new()
        let end = run_streaming(sh("sleep 30 & echo $$!; wait")) { out =>
            pid_text.push_bytes(out)
            pid_text.is_empty()
        }?
        assert end == .Stopped
        let probe = run_streaming(sh("sleep 0.2; kill -0 ${pid_text.to_str()?.trim()} 2>/dev/null")) { _ => true }?
        assert probe != .Exited(0)
    }
}

test "a silent child is stopped at its time limit" {
    provide { std.sys.SystemProcess, std.sys.Clock.Live } {
        let end = run_streaming(RunSpec { timeout_ns: 300_000_000, ..sh("sleep 30") }) { _ => true }?
        assert end == .TimedOut
    }
}

test "stderr can be left out" {
    provide { std.sys.SystemProcess, std.sys.Clock.Live } {
        let all = std.bytes.Bytes.new()
        let end = run_streaming(RunSpec { drop_stderr: true, ..sh("echo noise >&2; echo data") }) { out =>
            all.push_bytes(out)
            true
        }?
        assert end == .Exited(0) && all.to_str()? == "data\n"
    }
}

test "a failing exit code is reported" {
    provide { std.sys.SystemProcess, std.sys.Clock.Live } {
        assert run_streaming(sh("exit 7")) { _ => true }? == .Exited(7)
    }
}
````

Create `pkg/engine/clip_tests.blood`:

````blood
/// Long output keeps both ends.
namespace hades.engine

test "short output is kept whole" {
    let c = new_clip()
    c.push("one ")
    c.push("two")
    assert c.text() == "one two"
}

test "long output keeps its beginning and end and counts the rest" {
    let c = new_clip()
    c.push("first")
    let block = "x".repeat(10_000)
    for _ in 0..100 { c.push(block) }
    c.push("last")
    let t = c.text()
    assert t.starts_with("first") && t.ends_with("last")
    // 1,000,009 bytes in, 262,144 kept.
    assert t.contains("[737865 bytes left out]")
    assert t.len() < 263_000
}
````

- [ ] **Step 2: Run them and see them fail**

Run: `blood test pkg/engine`
Expected: the summary line shows `refused` above 0, naming `drop_stderr` and `new_clip`.

- [ ] **Step 3: Write the implementation**

Replace the contents of `pkg/engine/proc.blood`:

````blood
/// Runs one child process and hands its output over as it arrives.
namespace hades.engine

/// How long one wait for output lasts, so `on_output` can stop a silent child.
priv const POLL_NS: u64 = 50_000_000

pub struct RunSpec {
    pub program: str
    pub args: Vec<str>
    pub cwd: str = ""
    /// The whole environment as `KEY=VALUE`. Nothing is inherited.
    pub env: Vec<str> = []
    pub stdin: str = ""
    /// Drops stderr instead of merging it, for output that is parsed.
    pub drop_stderr: bool = false
    /// `0` means no limit.
    pub timeout_ns: u64 = 0
}

@derive(Copy, Eq, Show)
pub enum RunEnd {
    Exited { code: u8 }
    Signaled { number: u8 }
    Stopped
    TimedOut
    Lost
}

priv fn end_of(e: std.sys.Exit) -> RunEnd {
    match e {
        .Code { code } => .Exited(code)
        .Signal { number } => .Signaled(number)
        .Unknown => .Lost
    }
}

/// Streams stdout, merged with stderr unless `drop_stderr` is set, to `on_output`. It is also called with no bytes about
/// every 50 ms while the child is quiet. Returning `false` kills the child and its whole group.
pub fn run_streaming(spec: RunSpec, on_output: [u8] -> bool) -> RunEnd needs { std.sys.Process, std.sys.Clock } fails { std.sys.IoError } {
    let cmd = std.sys.command(spec.program)
    for a in spec.args { std.sys.arg(mut cmd, a) }
    cmd.cwd = spec.cwd.clone()
    cmd.env = .Some(spec.env.clone())
    cmd.timeout_ns = spec.timeout_ns
    let stderr: std.sys.Stream = if spec.drop_stderr { .Null } else { .MergeStdout }
    let opts = std.sys.SpawnOptions { stderr, ..std.sys.SpawnOptions.piped() }
    let child = std.sys.spawn_io(cmd, opts)?
    let started = std.sys.Clock.now()
    let stopped = false
    let failed: Option<std.sys.IoError> = try {
        if !spec.stdin.is_empty() { child.write_all(spec.stdin)? }
        child.close_stdin()
        let buf = std.bytes.Bytes.new()
        loop {
            buf.clear()
            // A quiet poll and an expired limit both arrive as `TimedOut`; the clock tells them apart.
            let n: Option<u64> = try { .Some(child.read_stdout_within(mut buf, POLL_NS)?) } catch {
                std.sys.IoError { kind, path } => {
                    let expired = spec.timeout_ns > 0 && std.sys.Clock.now() - started >= spec.timeout_ns
                    if !(kind is .TimedOut) || expired { fail std.sys.IoError { kind, path } }
                    .None
                }
            }
            if n == .Some(0) { break }
            if !on_output(buf.view_of()) {
                stopped = true
                break
            }
        }
        .None
    } catch { e => .Some(e) }
    if stopped {
        child.abort()
        return .Stopped
    }
    if failed is .Some(e) {
        child.abort()
        if e.kind is .TimedOut { return .TimedOut }
        fail e
    }
    end_of(child.close_exit()?)
}
````

Create `pkg/engine/clip.blood`:

````blood
/// Keeps the beginning and end of long output, and counts what was left out.
namespace hades.engine

priv const CLIP_HALF: u64 = 131_072

pub struct Clip { head: std.bytes.Bytes, tail: std.bytes.Bytes, dropped: u64 }

pub fn new_clip() -> Clip { Clip { head: std.bytes.Bytes.new(), tail: std.bytes.Bytes.new(), dropped: 0 } }

/// Memory stays bounded however much is pushed.
pub fn Clip.push(mut c: Clip, xs: [u8]) {
    let room = CLIP_HALF - c.head.len()
    let first = if xs.len() < room { xs.len() } else { room }
    c.head.push_bytes(xs[0..first])
    c.tail.push_bytes(xs[first..])
    if c.tail.len() > 2 * CLIP_HALF { c.shorten() }
}

priv fn Clip.shorten(mut c: Clip) {
    if c.tail.len() <= CLIP_HALF { return }
    let cut = c.tail.len() - CLIP_HALF
    let kept = std.bytes.Bytes.new()
    kept.push_bytes(c.tail.view_of()[cut..])
    c.dropped += cut
    c.tail = move kept
}

pub fn Clip.text(mut c: Clip) -> str {
    c.shorten()
    let head = std.text.from_utf8_lossy(c.head.view_of())
    let tail = std.text.from_utf8_lossy(c.tail.view_of())
    if c.dropped == 0 { "$head$tail" } else { "$head\n[${c.dropped} bytes left out]\n$tail" }
}
````

- [ ] **Step 4: Run the tests and lint, at the same time**

Run: `blood test pkg/engine & blood lint pkg/core pkg/engine pkg/proofs & wait`
Expected: `ok` with `failed=0` and `refused=0`, and `ok: 0 lint findings`.

- [ ] **Step 5: Commit**

```bash
git add pkg/engine/proc_tests.blood pkg/engine/clip_tests.blood pkg/engine/proc.blood pkg/engine/clip.blood
git commit -m "feat: separate stderr and clip long output"
```

### Task 4: Worktrees and commits

**Files:**
- Create: `pkg/engine/git.blood`, `pkg/engine/worktree.blood`, `pkg/engine/commit.blood`
- Modify: `pkg/engine/package.blood`, `pkg/proofs/package.blood`
- Test: `pkg/engine/git_tests.blood`

**Interfaces:**
- Consumes: `run_streaming` and `RunSpec.drop_stderr`
- Produces:
  - `GitError.Failed { command, detail }`, `GitPlace { git_dir, work_tree }`
  - `git_raw`, `git`, `git_read`, `git_asks`, `commit_id(p: GitPlace, rev: str) -> str`
  - `Workspace { task_id, branch, worktree, private_dir, git_dir }`, `Workspace.place`, `Workspace.is_clean`, `Workspace.remove(w, repo, force)`
  - `find_repo(path: str) -> str`, `repo_place(repo: str) -> GitPlace`, `open_workspace(data_dir: str, t: hades.core.Task) -> Workspace`
  - `commit_work(w, since: str, title: str, by: Actor) -> Option<str>`, `recorded_actor(w, commit: str) -> Option<Actor>`, `is_merging(p: GitPlace) -> bool`
  - `changes(w, base_branch: str) -> Vec<Change>`, `weakened_tests(all: Vec<Change>) -> Vec<Change>`

Each task gets a worktree and a private folder under the data folder. Every git command names the git folder explicitly and turns hooks off. The commit names the agent as author and carries `Hades-Task` and `Hades-Actor` lines, which recovery reads in Task 7. A person's commit uses their own git identity.

Removing a worktree refuses if it holds changes. The app passes `force` only after the person confirms. The branch always stays.

- [ ] **Step 1: Write the failing tests**

Create `pkg/engine/git_tests.blood`:

````blood
/// Worktrees and commits on real scratch repositories.
namespace hades.engine

/// A scratch home folder with its own git identity, and a repository with one commit.
struct Lab { root: str, repo: str, data: str }

priv fn lab_env(root: str) -> Vec<str> { ["HOME=$root/home", "PATH=/usr/bin:/bin"] }

/// Runs a setup script in the repository, failing the test if it fails.
fn Lab.run(l: Lab, script: str) needs { std.r#test.Asserts, std.sys.Process, std.sys.Clock } fails { std.sys.IoError } {
    let out = std.bytes.Bytes.new()
    let spec = RunSpec { program: "/bin/sh", args: ["-ec", script.clone()], cwd: l.repo.clone(), env: lab_env(l.root) }
    let end = run_streaming(spec) { b =>
        out.push_bytes(b)
        true
    }?
    if end != .Exited(0) { std.r#test.fail_msg("$script: ${std.text.from_utf8_lossy(out.view_of())}") }
}

priv fn make_lab(root: str) -> Lab needs { std.r#test.Asserts, std.sys.Process, std.sys.Clock, std.sys.Fs } fails { std.sys.IoError } {
    let real = std.path.resolve(root)?
    for d in ["home", "repo", "data dir"] { std.sys.Fs.make_dir_all("$real/$d")? }
    let l = Lab { root: real.clone(), repo: "$real/repo", data: "$real/data dir" }
    l.run("git config --global user.name Pat; git config --global user.email pat@example.com; git init -q -b main; printf 'one\\ntwo\\n' > a.txt; echo ok > a_test.txt; git add .; git commit -qm first")?
    l
}

priv fn head_of(l: Lab, rev: str) -> str needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    commit_id(repo_place(l.repo), rev)?
}

priv fn task_in(l: Lab, base: str) -> hades.core.Task {
    hades.core.Task { id: "t1", title: "Try it", repo: l.repo.clone(), base_branch: "main", base_commit: base.clone() }
}

priv fn builder() -> hades.core.Actor { hades.core.agent("builder") }

bundle LabHost = { std.sys.SystemProcess, std.sys.SystemFs, std.sys.Clock.Live }

test "a task gets its own worktree and reopening finds it again" {
    provide { LabHost, std.sys.SystemEnv } {
        let tmp = std.r#test.TempDir.with_prefix("hades-git")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let l = make_lab(tmp.path())?
        let t = task_in(l, head_of(l, "main")?)
        let w = open_workspace(l.data, t)?
        assert std.sys.Fs.read_text("${w.worktree}/a.txt")? == "one\ntwo\n"
        assert open_workspace(l.data, t)?.worktree == w.worktree
        assert commit_id(w.place(), "HEAD")? == t.base_commit
        std.sys.write_text("${w.worktree}/new.txt", "x")?
        assert !w.is_clean()?
        let refused = try { w.remove(l.repo, false)?; false } catch { GitError.Failed { .. } => true, std.sys.IoError { .. } => false }
        assert refused && std.sys.Fs.exists("${w.worktree}/new.txt")?
        w.remove(l.repo, true)?
        assert !std.sys.Fs.exists(w.worktree)?
        assert head_of(l, "hades/t1")? == t.base_commit
    }
}

test "commits name the actor and skip hooks" {
    provide { LabHost, std.sys.SystemEnv } {
        let tmp = std.r#test.TempDir.with_prefix("hades-git")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let l = make_lab(tmp.path())?
        l.run("printf '#!/bin/sh\\ntouch ${l.root}/hook-ran\\nexit 1\\n' > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit; cp .git/hooks/pre-commit .git/hooks/post-commit")?
        let t = task_in(l, head_of(l, "main")?)
        let w = open_workspace(l.data, t)?
        assert commit_work(w, t.base_commit, "Nothing", builder())? is .None
        std.sys.write_text("${w.worktree}/b.txt", "b\n")?
        std.sys.write_text("${w.worktree}/a_test.txt", "weaker\n")?
        let c = commit_work(w, t.base_commit, "Add b", builder())? ?? ""
        assert c.len() == 40 && w.is_clean()?
        assert recorded_actor(w, c)? == .Some(builder())
        assert recorded_actor(w, t.base_commit)? is .None
        assert !std.sys.Fs.exists("${l.root}/hook-ran")?
        let all = changes(w, "main")?
        assert all.len() == 2
        assert weakened_tests(all) == [Change { path: "a_test.txt", kind: .Edited }]
    }
}

test "odd task IDs are refused" {
    for bad in ["", "../x", "A", "-x", "a b", "a/b"] { assert !is_plain_id(bad) }
    assert is_plain_id("t-1")
}

test "the repository is found from any folder inside it" {
    provide { LabHost, std.sys.SystemEnv } {
        let tmp = std.r#test.TempDir.with_prefix("hades-git")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let l = make_lab(tmp.path())?
        std.sys.Fs.make_dir_all("${l.repo}/deep/er")?
        assert find_repo("${l.repo}/deep/er")? == l.repo
        let w = open_workspace(l.data, task_in(l, head_of(l, "main")?))?
        assert find_repo(w.worktree)? == l.repo
    }
}
````

- [ ] **Step 2: Run them and see them fail**

Run: `blood test pkg/engine`
Expected: the summary line shows `refused` above 0, naming `open_workspace`, `commit_work` and `find_repo`.

- [ ] **Step 3: Write the implementation**

Replace the contents of `pkg/engine/package.blood`:

````blood
/// Everything that touches the system: processes, the sandbox and the event store.
Package {
    name: "hades.engine"
    caps: [.Clock, .Env, .Fs, .Process, .Stdio]
    deps: [
        Dep { name: "hades.core" }
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "sql.sqlite", source: .Blood, caps: [.Clock, .Fs, .Stdio] }
    ]
}
````

Replace the contents of `pkg/proofs/package.blood`:

````blood
/// Programs that prove the riskiest assumptions on a real Mac. Not part of the app.
Package {
    name: "hades.proofs"
    deps: [
        Dep { name: "hades.core" }
        Dep { name: "hades.engine", caps: [.Clock, .Env, .Fs, .Process, .Stdio] }
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "sql.sqlite", source: .Blood, caps: [.Clock, .Fs, .Stdio] }
        Dep { name: "ui", source: .Blood, allow_ffi: true, allow_callbacks: ["blood_ui_live_relayout_cb"] }
        Dep { name: "ui.app", source: .Blood, allow_ffi: true }
    ]
}
````

Create `pkg/engine/git.blood`:

````blood
/// Runs git on the engine's behalf. Agents never run these commands.
namespace hades.engine

@derive(Eq, Show)
pub enum GitError {
    /// git refused. `detail` is what it printed.
    Failed { command: str, detail: str }
}

/// Where git runs. `git_dir` is always given for a task's worktree, so its `.git` file is never
/// trusted. It is empty only when looking up a folder the person picked.
pub struct GitPlace {
    pub git_dir: str
    pub work_tree: str
}

pub struct GitOut { pub code: u8, pub text: str }

/// Hooks and monitors can live in files an agent edits, so they never run. Signing could stop
/// and ask for a passphrase.
priv const SAFE: [str; 10] = [
    "-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false", "-c", "commit.gpgsign=false",
    "-c", "gc.auto=0", "-c", "maintenance.auto=false",
]

priv const GIT_TIMEOUT_NS: u64 = 120_000_000_000

/// Runs git and returns its exit code and output, whatever the code is.
pub fn git_raw(p: GitPlace, args: Vec<str>, drop_stderr: bool = false) -> GitOut needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let all: Vec<str> = []
    for s in SAFE { all.push(s.clone()) }
    if !p.git_dir.is_empty() { all.push("--git-dir=${p.git_dir}") }
    if !p.work_tree.is_empty() { all.push("--work-tree=${p.work_tree}") }
    for a in args { all.push(a.clone()) }
    let home = std.sys.Env.var("HOME") ?? "/var/empty"
    let out = std.bytes.Bytes.new()
    let spec = RunSpec {
        program: "/usr/bin/git", args: move all, cwd: p.work_tree.clone(), timeout_ns: GIT_TIMEOUT_NS, drop_stderr
        env: ["HOME=$home", "PATH=/opt/homebrew/bin:/usr/bin:/bin", "LC_ALL=C", "GIT_TERMINAL_PROMPT=0", "GIT_EDITOR=true"]
    }
    let end = run_streaming(spec) { b =>
        out.push_bytes(b)
        true
    }?
    let text = std.text.from_utf8_lossy(out.view_of())
    match end {
        .Exited(code) => GitOut { code, text }
        _ => fail .Failed { command: std.text.join(args, " "), detail: "git did not finish: $end" }
    }
}

/// Runs git, failing unless it exits with 0. Returns its output without the final newline.
pub fn git(p: GitPlace, args: Vec<str>) -> str needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let r = git_raw(p, args)?
    if r.code != 0 { fail .Failed { command: std.text.join(args, " "), detail: r.text.trim() } }
    r.text.trim()
}

/// Like `git`, for output that is parsed: warnings are dropped so they cannot be mistaken for data.
pub fn git_read(p: GitPlace, args: Vec<str>) -> str needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let r = git_raw(p, args, true)?
    if r.code != 0 { fail .Failed { command: std.text.join(args, " "), detail: "exit code ${r.code}" } }
    r.text
}

/// The full commit ID that `rev` names.
pub fn commit_id(p: GitPlace, rev: str) -> str needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    git_read(p, ["rev-parse", "--verify", "--end-of-options", "$rev^{commit}"])?.trim()
}

/// A yes-or-no git question: 0 is yes, 1 is no, anything else is an error.
pub fn git_asks(p: GitPlace, args: Vec<str>) -> bool needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let r = git_raw(p, args)?
    if r.code > 1 { fail .Failed { command: std.text.join(args, " "), detail: r.text.trim() } }
    r.code == 0
}
````

Create `pkg/engine/worktree.blood`:

````blood
/// One git worktree and one private folder per task.
namespace hades.engine

/// Where a task's files live. Every path is a real path.
pub struct Workspace {
    pub task_id: str
    pub branch: str
    pub worktree: str
    pub private_dir: str
    /// git's own folder for this worktree, inside the person's repository.
    pub git_dir: str
}

pub fn Workspace.place(w: Workspace) -> GitPlace { GitPlace { git_dir: w.git_dir.clone(), work_tree: w.worktree.clone() } }

/// The person's repository, for commands that do not touch any files.
pub fn repo_place(repo: str) -> GitPlace { GitPlace { git_dir: "$repo/.git", work_tree: "" } }

/// The main folder of the repository that holds `path`. This is what a task stores as its `repo`.
pub fn find_repo(path: str) -> str needs { std.sys.Process, std.sys.Clock, std.sys.Env, std.sys.Fs } fails { std.sys.IoError, GitError } {
    let dir = std.path.resolve(path)?
    let common = git_read(GitPlace { git_dir: "", work_tree: dir }, ["rev-parse", "--path-format=absolute", "--git-common-dir"])?.trim()
    if !common.ends_with("/.git") { fail GitError.Failed { command: "open repository", detail: "Hades needs an ordinary repository with a .git folder" } }
    common[0..common.len() - 5].clone()
}

/// Task IDs become folder and branch names, so only plain ones are allowed.
priv fn is_plain_id(id: str) -> bool {
    let bytes: [u8] = id
    if bytes.len() == 0 || bytes.len() > 64 { return false }
    for b in bytes {
        let ok = (b >= 'a' && b <= 'z') || (b >= '0' && b <= '9') || b == '-'
        if !ok { return false }
    }
    bytes[0] != '-'
}

/// Opens the task's worktree, creating it at `base_commit` the first time.
pub fn open_workspace(data_dir: str, t: hades.core.Task) -> Workspace needs { std.sys.Process, std.sys.Clock, std.sys.Env, std.sys.Fs } fails { std.sys.IoError, GitError } {
    if !is_plain_id(t.id) { fail GitError.Failed { command: "open workspace", detail: "unusable task ID" } }
    std.sys.Fs.make_dir_all("$data_dir/worktrees")?
    std.sys.Fs.make_dir_all("$data_dir/private/${t.id}")?
    let root = std.path.resolve(data_dir)?
    let worktree = "$root/worktrees/${t.id}"
    let branch = "hades/${t.id}"
    let place = repo_place(t.repo)
    if !std.sys.Fs.exists(worktree)? {
        // A crash can leave git's record of a worktree whose folder is gone.
        let _ = git(place, ["worktree", "prune"])?
        let exists = git_asks(place, ["show-ref", "--verify", "--quiet", "refs/heads/$branch"])?
        let args: Vec<str> = if exists { [worktree.clone(), branch.clone()] } else { ["-b", branch.clone(), worktree.clone(), t.base_commit.clone()] }
        let all: Vec<str> = ["worktree", "add", "--quiet"]
        for a in args { all.push(a.clone()) }
        let _ = git(place, all)?
    }
    Workspace { task_id: t.id.clone(), branch, git_dir: "${t.repo}/.git/worktrees/${t.id}", worktree, private_dir: "$root/private/${t.id}" }
}

/// Files that differ from the last commit, including new ones that are not ignored.
pub fn Workspace.is_clean(w: Workspace) -> bool needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    git_read(w.place(), ["status", "--porcelain"])?.is_empty()
}

/// Removes the worktree. Refuses if it holds changes, unless the person confirmed with `force`.
/// The branch stays, so committed work is never lost.
pub fn Workspace.remove(w: Workspace, repo: str, force: bool) needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let args: Vec<str> = ["worktree", "remove"]
    if force { args.push("--force") }
    args.push(w.worktree.clone())
    let _ = git(repo_place(repo), args)?
}
````

Create `pkg/engine/commit.blood`:

````blood
/// Commits made by the engine, always in the name of whoever did the work.
namespace hades.engine

priv fn actor_label(a: hades.core.Actor) -> str { "${actor_kind_name(a.kind)}/${a.id}" }

/// Reads the actor back out of a commit the engine made.
priv fn actor_of_label(s: str) -> Option<hades.core.Actor> {
    let cut = s.find("/") ?? return .None
    let kind = actor_kind_of(s[0..cut])
    if kind is .Some(k) { .Some(hades.core.Actor { kind: k, id: s[cut + 1..].clone() }) } else { .None }
}

priv fn commit_args(title: str, task_id: str, by: hades.core.Actor) -> Vec<str> {
    let args: Vec<str> = [
        "commit", "--quiet", "--no-verify", "--cleanup=verbatim",
        "-m", title.clone(), "-m", "Hades-Task: $task_id\nHades-Actor: ${actor_label(by)}",
    ]
    // A person's commit uses their own git identity. An agent's names the agent as author.
    if !(by.kind is .Person) { args.push("--author=Hades ${by.id} <${by.id}@hades.invalid>") }
    args
}

/// Whether a merge was started but not committed.
priv fn is_merging(p: GitPlace) -> bool needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    git_asks(p, ["rev-parse", "--verify", "--quiet", "MERGE_HEAD"])?
}

/// Commits everything in the worktree and returns the new commit, or `.None` if nothing changed
/// since `since`. Fails if a merge conflict is still marked in a file.
pub fn commit_work(w: Workspace, since: str, title: str, by: hades.core.Actor) -> Option<str> needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let p = w.place()
    let _ = git(p, ["add", "--all"])?
    let merging = is_merging(p)?
    if merging {
        let marked = git_read(p, ["diff", "--cached", "--name-only", "-G^<<<<<<< "])?.trim()
        if !marked.is_empty() { fail GitError.Failed { command: "commit", detail: "A merge conflict is still marked in:\n$marked" } }
    }
    let same = git_asks(p, ["diff", "--cached", "--quiet"])?
    if merging || !same { let _ = git(p, commit_args(title, w.task_id, by))? }
    let head = commit_id(p, "HEAD")?
    if head == since { .None } else { .Some(head) }
}

/// Who the engine recorded as the author of `commit` for this task, if it made that commit.
pub fn recorded_actor(w: Workspace, commit: str) -> Option<hades.core.Actor> needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let text = git_read(w.place(), ["log", "-1", "--format=%(trailers:key=Hades-Task,valueonly)%(trailers:key=Hades-Actor,valueonly)", commit.clone()])?
    let lines: Vec<str> = [l.trim() for l in text.lines() if !l.trim().is_empty()]
    if lines.len() == 2 && lines[0] == w.task_id { actor_of_label(lines[1]) } else { .None }
}

@derive(Copy, Eq, Show)
pub enum ChangeKind { Added, Edited, Deleted }

@derive(Eq, Show)
pub struct Change { pub path: str, pub kind: ChangeKind }

/// Files the task changed since it left the base branch.
pub fn changes(w: Workspace, base_branch: str) -> Vec<Change> needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let text = git_read(w.place(), ["diff", "--no-renames", "--no-ext-diff", "--name-status", "-z", "refs/heads/$base_branch...HEAD"])?
    let parts = text.split("\0")
    let out: Vec<Change> = []
    let i: u64 = 0
    while i + 1 < parts.len() {
        let kind: ChangeKind = if parts[i] == "A" { .Added } else if parts[i] == "D" { .Deleted } else { .Edited }
        out.push(Change { path: parts[i + 1].clone(), kind })
        i += 2
    }
    out
}

/// Existing test files the change edits or deletes, which could weaken a gate.
pub fn weakened_tests(all: Vec<Change>) -> Vec<Change> {
    all.filter { c =>
        let p = std.text.lower(c.path)
        c.kind != .Added && (p.contains("test") || p.contains("spec"))
    }
}
````

- [ ] **Step 4: Run the tests and lint, at the same time**

Run: `blood test pkg/engine & blood lint pkg/core pkg/engine pkg/proofs & wait`
Expected: `ok` with `failed=0` and `refused=0`, and `ok: 0 lint findings`.

- [ ] **Step 5: Commit**

```bash
git add pkg/engine/git_tests.blood pkg/engine/package.blood pkg/proofs/package.blood pkg/engine/git.blood pkg/engine/worktree.blood pkg/engine/commit.blood
git commit -m "feat: add task worktrees and engine commits"
```

### Task 5: Merging

**Files:**
- Create: `pkg/engine/merge.blood`
- Test: `pkg/engine/merge_tests.blood`

**Interfaces:**
- Consumes: `GitPlace`, `Workspace`, `commit_work` and `commit_args` from Task 4
- Produces:
  - `Synced { UpToDate, Merged { commit }, Conflict { files } }` from `sync_base(w: Workspace, base_branch: str)`
  - `Landed { Done, Waiting { reason }, BaseMoved }` from `land(repo: str, base_branch: str, commit: str)`

If the base branch moved, it is merged into the task first, which makes a new commit. A conflict stays marked in the worktree for the builder, and `commit_work` refuses while a marker is left. Landing only ever moves the base branch forward. If that branch is checked out with uncommitted changes, nothing is touched and the person is told why.

- [ ] **Step 1: Write the failing tests**

Create `pkg/engine/merge_tests.blood`:

````blood
/// Bringing the base branch in, and landing, on real scratch repositories.
namespace hades.engine

test "landing moves the base branch and the person's checkout" {
    provide { LabHost, std.sys.SystemEnv } {
        let tmp = std.r#test.TempDir.with_prefix("hades-git")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let l = make_lab(tmp.path())?
        let t = task_in(l, head_of(l, "main")?)
        let w = open_workspace(l.data, t)?
        std.sys.write_text("${w.worktree}/b.txt", "b\n")?
        let c = commit_work(w, t.base_commit, "Add b", builder())? ?? ""
        l.run("echo mine >> a.txt")?
        assert land(l.repo, "main", c)? is .Waiting(_)
        assert std.sys.Fs.read_text("${l.repo}/a.txt")? == "one\ntwo\nmine\n"
        assert head_of(l, "main")? == t.base_commit
        l.run("git checkout -q a.txt")?
        assert land(l.repo, "main", c)? == .Done
        assert head_of(l, "main")? == c
        assert std.sys.Fs.read_text("${l.repo}/b.txt")? == "b\n"
    }
}

test "landing works when the base branch is not checked out" {
    provide { LabHost, std.sys.SystemEnv } {
        let tmp = std.r#test.TempDir.with_prefix("hades-git")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let l = make_lab(tmp.path())?
        let t = task_in(l, head_of(l, "main")?)
        let w = open_workspace(l.data, t)?
        std.sys.write_text("${w.worktree}/b.txt", "b\n")?
        let c = commit_work(w, t.base_commit, "Add b", builder())? ?? ""
        l.run("git checkout -q -b other; echo mine >> a.txt")?
        assert land(l.repo, "main", c)? == .Done
        assert head_of(l, "main")? == c
        assert std.sys.Fs.read_text("${l.repo}/a.txt")? == "one\ntwo\nmine\n"
    }
}

test "a moved base branch is merged in before landing" {
    provide { LabHost, std.sys.SystemEnv } {
        let tmp = std.r#test.TempDir.with_prefix("hades-git")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let l = make_lab(tmp.path())?
        let t = task_in(l, head_of(l, "main")?)
        let w = open_workspace(l.data, t)?
        std.sys.write_text("${w.worktree}/b.txt", "b\n")?
        let c = commit_work(w, t.base_commit, "Add b", builder())? ?? ""
        assert sync_base(w, "main")? == .UpToDate
        l.run("echo c > c.txt; git add .; git commit -qm c")?
        assert land(l.repo, "main", c)? == .BaseMoved
        let synced = sync_base(w, "main")?
        assert synced is .Merged(_)
        let m = commit_id(w.place(), "HEAD")?
        assert synced == .Merged(m.clone()) && recorded_actor(w, m)? == .Some(hades.core.engine())
        assert land(l.repo, "main", m)? == .Done
    }
}

test "a conflict is left for the builder and cannot be committed unresolved" {
    provide { LabHost, std.sys.SystemEnv } {
        let tmp = std.r#test.TempDir.with_prefix("hades-git")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let l = make_lab(tmp.path())?
        let t = task_in(l, head_of(l, "main")?)
        let w = open_workspace(l.data, t)?
        std.sys.write_text("${w.worktree}/a.txt", "ONE\ntwo\n")?
        let c = commit_work(w, t.base_commit, "Shout", builder())? ?? ""
        l.run("printf 'uno\\ntwo\\n' > a.txt; git commit -qam uno")?
        assert sync_base(w, "main")? == .Conflict(["a.txt"])
        let refused = try { let _ = commit_work(w, c, "Merge", builder())?; false } catch { GitError.Failed { .. } => true, std.sys.IoError { .. } => false }
        assert refused && commit_id(w.place(), "HEAD")? == c
        std.sys.write_text("${w.worktree}/a.txt", "UNO\ntwo\n")?
        let m = commit_work(w, c, "Merge", builder())? ?? ""
        assert sync_base(w, "main")? == .UpToDate
        assert land(l.repo, "main", m)? == .Done
    }
}
````

- [ ] **Step 2: Run them and see them fail**

Run: `blood test pkg/engine`
Expected: the summary line shows `refused` above 0, naming `sync_base` and `land`.

- [ ] **Step 3: Write the implementation**

Create `pkg/engine/merge.blood`:

````blood
/// Bringing the base branch into a task, and the finished task into the base branch.
namespace hades.engine

@derive(Eq, Show)
pub enum Synced {
    /// The task already contains the base branch.
    UpToDate
    /// The base branch was merged in, making this new commit.
    Merged { commit: str }
    /// The conflicts are marked in the worktree. The next `commit_work` finishes the merge.
    Conflict { files: Vec<str> }
}

@derive(Eq, Show)
pub enum Landed {
    Done
    /// Nothing was changed. `reason` is written for the person.
    Waiting { reason: str }
    /// The base branch moved, so the approval no longer describes the result.
    BaseMoved
}

/// Merges the base branch into the task branch if it has moved.
pub fn sync_base(w: Workspace, base_branch: str) -> Synced needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let p = w.place()
    let base = commit_id(p, "refs/heads/$base_branch")?
    if git_asks(p, ["merge-base", "--is-ancestor", base.clone(), "HEAD"])? { return .UpToDate }
    let r = git_raw(p, ["merge", "--quiet", "--no-commit", "--no-ff", "--no-verify", base.clone()])?
    let files = git_read(p, ["diff", "--name-only", "--diff-filter=U", "-z"])?.split("\0").filter { f => !f.is_empty() }
    if files.len() > 0 { return .Conflict(files) }
    if r.code != 0 { fail GitError.Failed { command: "merge $base_branch", detail: r.text.trim() } }
    let _ = git(p, commit_args("Merge $base_branch", w.task_id, hades.core.engine()))?
    .Merged(commit_id(p, "HEAD")?)
}

/// The folder that has `branch` checked out, if any.
priv fn checkout_of(repo: str, branch: str) -> Option<str> needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let folder = ""
    for line in git_read(repo_place(repo), ["worktree", "list", "--porcelain", "-z"])?.split("\0") {
        if line.starts_with("worktree ") { folder = line[9..].clone() }
        if line == "branch refs/heads/$branch" { return .Some(folder) }
    }
    .None
}

/// Moves the base branch forward to `commit`, which must already contain it. Never forces.
pub fn land(repo: str, base_branch: str, commit: str) -> Landed needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let p = repo_place(repo)
    let base = commit_id(p, "refs/heads/$base_branch")?
    if base == commit { return .Done }
    if !git_asks(p, ["merge-base", "--is-ancestor", base.clone(), commit.clone()])? { return .BaseMoved }
    match checkout_of(repo, base_branch)? {
        .None => {
            // The last argument makes git refuse if the branch moved in the meantime.
            let _ = git(p, ["update-ref", "-m", "hades: merge", "refs/heads/$base_branch", commit.clone(), base.clone()])?
        }
        .Some(folder) => {
            let git_dir = git_read(GitPlace { git_dir: "$folder/.git", work_tree: "" }, ["rev-parse", "--absolute-git-dir"])?.trim()
            let there = GitPlace { git_dir, work_tree: folder.clone() }
            if !git_read(there, ["status", "--porcelain", "--untracked-files=no"])?.is_empty() {
                return .Waiting("$base_branch is checked out in $folder with uncommitted changes. Commit or put them aside, then try again.")
            }
            let r = git_raw(there, ["merge", "--ff-only", "--quiet", commit.clone()])?
            if r.code != 0 { return .Waiting("git could not update $folder: ${r.text.trim()}") }
        }
    }
    .Done
}
````

- [ ] **Step 4: Run the tests and lint, at the same time**

Run: `blood test pkg/engine & blood lint pkg/core pkg/engine pkg/proofs & wait`
Expected: `ok` with `failed=0` and `refused=0`, and `ok: 0 lint findings`.

- [ ] **Step 5: Commit**

```bash
git add pkg/engine/merge_tests.blood pkg/engine/merge.blood
git commit -m "feat: add merging without force or data loss"
```

### Task 6: Test and merge stations

**Files:**
- Create: `pkg/engine/testrun.blood`, `pkg/engine/flow.blood`
- Test: `pkg/engine/flow_tests.blood`

**Interfaces:**
- Consumes: everything from Tasks 1 to 5
- Produces:
  - `run_tests(w, t, toolchains: Vec<str>) -> Outcome`, `set_aside(w) -> Option<str>`, `mismatch(w, head: str) -> Option<str>`, `policy_of(w, t, toolchains) -> SandboxPolicy`, `COMMAND_TIMEOUT_NS`
  - `record(device: str, t: Task, by: Actor, body: Body) -> Task`
  - `advance(device: str, w: Workspace, t: Task, toolchains: Vec<str>) -> Advanced`, with `Advanced { task, waiting: str }`
  - `run_networked(device, w, t, toolchains, on_output) -> Networked`, with `Networked { task, end: RunEnd }`

`advance` does the engine's next piece of work. Tests run only when the worktree is exactly the task's commit, so the result always describes that commit. Anything the tests change is saved under `refs/hades/leftovers/` before the commit is restored.

A git or sandbox failure pauses the task with the reason. A store failure is passed up and stops all work, as the spec requires.

- [ ] **Step 1: Write the failing tests**

Create `pkg/engine/flow_tests.blood`:

````blood
/// The engine's stations, on real repositories with a real log.
namespace hades.engine

priv struct Rig { lab: Lab, w: Workspace, t: hades.core.Task }

/// A task at Build whose tests pass while `ok.txt` exists.
priv fn make_rig(root: str, test_command: str) -> Rig needs { std.r#test.Asserts, sql.Db, sql.sqlite.Sqlite, std.sys.Process, std.sys.Clock, std.sys.Env, std.sys.Fs } fails { std.sys.IoError, GitError, sql.Error, hades.core.RuleError } {
    open_store()?
    let l = make_lab(root)?
    let base = head_of(l, "main")?
    let pat = hades.core.person("pat")
    let created: hades.core.Body = .TaskCreated { title: "Try it", repo: l.repo.clone(), base_branch: "main", base_commit: base, local_network: false }
    let first = append("dev", "t1", pat, created)?
    let t0 = hades.core.apply(.None, first)?
    let w = open_workspace(l.data, t0)?
    let planner = hades.core.agent("planner")
    let t1 = record("dev", t0, planner, .SpecSubmitted { goal: "g", criteria: ["c"], test_command: test_command.clone() })?
    let t2 = record("dev", t1, pat, .Approved { station: .Spec, commit: "" })?
    let steps: Vec<hades.core.PlanStep> = [hades.core.PlanStep { text: "s", files: [], meets: [0] }]
    let t = record("dev", t2, planner, .PlanSubmitted(steps))?
    Rig { lab: l, w, t }
}

/// The builder writes a file and the engine commits and records it.
priv fn build(r: Rig, t: hades.core.Task, name: str, text: str) -> hades.core.Task needs { sql.Db, std.sys.Process, std.sys.Clock, std.sys.Env, std.sys.Fs } fails { std.sys.IoError, GitError, sql.Error, hades.core.RuleError } {
    std.sys.write_text("${r.w.worktree}/$name", text)?
    let since = if t.head.is_empty() { t.base_commit.clone() } else { t.head.clone() }
    let c = commit_work(r.w, since, "Work on $name", builder())? ?? ""
    record("dev", t, builder(), .Committed(c))?
}

/// Runs the tests, then has the reviewer approve.
priv fn test_and_review(r: Rig, t: hades.core.Task) -> hades.core.Task needs { sql.Db, std.sys.Process, std.sys.Clock, std.sys.Env } fails { sql.Error, hades.core.RuleError } {
    let tested = advance("dev", r.w, t, [])?.task
    record("dev", tested, hades.core.agent("reviewer"), .Approved { station: .Review, commit: tested.head.clone() })?
}

priv fn approve_merge(t: hades.core.Task) -> hades.core.Task needs { sql.Db, std.sys.Clock } fails { sql.Error, hades.core.RuleError } {
    record("dev", t, hades.core.person("pat"), .Approved { station: .Merge, commit: t.head.clone() })?
}

bundle Flow = { LabHost, std.sys.SystemEnv, sql.sqlite.Memory }

test "a change goes from build to the base branch" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "test -f ok.txt && echo fine")?
        let failed = advance("dev", r.w, build(r, r.t, "b.txt", "b\n")?, [])?.task
        assert failed.station == .Build && failed.rounds == 1
        let t = test_and_review(r, build(r, failed, "ok.txt", "ok\n")?)?
        assert t.station == .Merge && t.status == .WaitingForPerson
        assert advance("dev", r.w, t, [])?.task == t
        r.lab.run("echo mine >> a.txt")?
        let held = advance("dev", r.w, approve_merge(t)?, [])?
        assert held.waiting.contains("uncommitted changes") && held.task.status == .Queued
        r.lab.run("git checkout -q a.txt")?
        let done = advance("dev", r.w, held.task, [])?.task
        assert done.status == .Merged && head_of(r.lab, "main")? == done.head
        assert hades.core.replay(load("t1")?)? == done
    }
}

test "tests cannot change the commit and nothing they write is lost" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "echo changed > a.txt; echo new > junk.txt; exit 0")?
        let t = advance("dev", r.w, build(r, r.t, "b.txt", "b\n")?, [])?.task
        assert t.station == .Review && r.w.is_clean()?
        assert std.sys.Fs.read_text("${r.w.worktree}/a.txt")? == "one\ntwo\n"
        let refs = git_read(r.w.place(), ["for-each-ref", "--format=%(refname)", "refs/hades/leftovers/t1"])?.trim()
        assert git_read(r.w.place(), ["show", "$refs:junk.txt"])? == "new\n"
    }
}

test "a dirty worktree pauses instead of testing something else" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "true")?
        let t = build(r, r.t, "b.txt", "b\n")?
        std.sys.write_text("${r.w.worktree}/b.txt", "edited\n")?
        let paused = advance("dev", r.w, t, [])?.task
        assert paused.status == .Paused && paused.last_reason.contains("uncommitted changes")
        assert std.sys.Fs.read_text("${r.w.worktree}/b.txt")? == "edited\n"
    }
}

test "a moved base branch means testing and reviewing again" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "true")?
        let t = approve_merge(test_and_review(r, build(r, r.t, "b.txt", "b\n")?)?)?
        r.lab.run("echo c > c.txt; git add .; git commit -qm c")?
        let again = advance("dev", r.w, t, [])?.task
        assert again.station == .Test && again.merge_commit.is_empty() && again.head != t.head
        let done = advance("dev", r.w, approve_merge(test_and_review(r, again)?)?, [])?.task
        assert done.status == .Merged
    }
}

test "a conflict goes back to the builder, whose next commit finishes the merge" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "true")?
        let t = test_and_review(r, build(r, r.t, "a.txt", "ONE\ntwo\n")?)?
        r.lab.run("printf 'uno\\ntwo\\n' > a.txt; git commit -qam uno")?
        let back = advance("dev", r.w, t, [])?.task
        assert back.station == .Build && back.last_reason.contains("a.txt")
        let done = advance("dev", r.w, approve_merge(test_and_review(r, build(r, back, "a.txt", "UNO\ntwo\n")?)?)?, [])?.task
        assert done.status == .Merged
    }
}

test "an approval lets one command use the network once" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "true")?
        let running = record("dev", r.t, builder(), .StationStarted(.Build))?
        let asked = record("dev", running, builder(), .NetworkRequested("echo ran"))?
        let ok = record("dev", asked, hades.core.person("pat"), .NetworkApproved("echo ran"))?
        let out = new_clip()
        let ran = run_networked("dev", r.w, ok, []) { b =>
            out.push(b)
            true
        }?
        assert ran.end == .Exited(0) && out.text() == "ran\n"
        let twice = try { let _ = run_networked("dev", r.w, ran.task, []) { _ => true }?; true } catch { hades.core.RuleError.NotApproved => false, _ => ? }
        assert !twice
    }
}
````

- [ ] **Step 2: Run them and see them fail**

Run: `blood test pkg/engine`
Expected: the summary line shows `refused` above 0, naming `advance`, `record` and `run_networked`.

- [ ] **Step 3: Write the implementation**

Create `pkg/engine/testrun.blood`:

````blood
/// Runs the approved test command on exactly the commit that will be judged.
namespace hades.engine

pub const COMMAND_TIMEOUT_NS: u64 = 600_000_000_000

/// What came of a piece of engine work that can go wrong without it being anyone's fault.
@derive(Eq, Show)
pub enum Outcome {
    Finished { exit_code: i64, output: str }
    /// The task should pause and show `reason`.
    Stuck { reason: str }
}

/// Exit codes follow the shell: 128 plus the signal, and 124 for a timeout.
priv fn exit_code_of(end: RunEnd) -> i64 {
    match end {
        .Exited(code) => code.to_i64()
        .Signaled(n) => 128 + n.to_i64()
        .TimedOut => 124
        .Stopped | .Lost => 1
    }
}

/// Saves any uncommitted changes under `refs/hades/leftovers/`, then restores the commit.
/// Returns the saved commit, or `.None` if there was nothing to save. Also ends an unfinished merge.
pub fn set_aside(w: Workspace) -> Option<str> needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let p = w.place()
    if w.is_clean()? && !is_merging(p)? { return .None }
    let _ = git(p, ["add", "--all"])?
    let tree = git_read(p, ["write-tree"])?.trim()
    let saved = git_read(p, ["commit-tree", tree, "-p", "HEAD", "-m", "Left over from ${w.task_id}"])?.trim()
    let _ = git(p, ["update-ref", "refs/hades/leftovers/${w.task_id}/$saved", saved.clone()])?
    let _ = git(p, ["reset", "--hard", "--quiet", "HEAD"])?
    .Some(saved)
}

/// Why the worktree is not exactly the task's commit, or `.None` if it is.
pub fn mismatch(w: Workspace, head: str) -> Option<str> needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let actual = commit_id(w.place(), "HEAD")?
    if actual != head { return .Some("The worktree is at $actual, but the task is at $head.") }
    if !w.is_clean()? { return .Some("${w.worktree} has uncommitted changes. Commit or remove them, then resume.") }
    .None
}

/// The sandbox for this task's commands.
pub fn policy_of(w: Workspace, t: hades.core.Task, toolchains: Vec<str>) -> SandboxPolicy {
    SandboxPolicy {
        worktree: w.worktree.clone(), private_dir: w.private_dir.clone(), toolchains: toolchains.clone()
        network: if t.local_network { .Local } else { .None }
    }
}

priv fn try_tests(w: Workspace, t: hades.core.Task, toolchains: Vec<str>) -> Outcome needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError, SandboxError } {
    if mismatch(w, t.head)? is .Some(reason) { return .Stuck(reason.clone()) }
    let out = new_clip()
    let end = run_sandboxed(policy_of(w, t, toolchains), t.test_command, COMMAND_TIMEOUT_NS, { b =>
        out.push(b)
        true
    })?
    let output = out.text()
    if end is .TimedOut { output.push("\n[stopped after 10 minutes]") }
    if set_aside(w)? is .Some(saved) { output.push("\n[files changed by the tests were saved as $saved]") }
    .Finished { exit_code: exit_code_of(end), output }
}

pub fn run_tests(w: Workspace, t: hades.core.Task, toolchains: Vec<str>) -> Outcome needs { std.sys.Process, std.sys.Clock, std.sys.Env } {
    try { try_tests(w, t, toolchains)? } catch {
        GitError.Failed { command, detail } => .Stuck("The tests could not run: git $command: $detail")
        std.sys.IoError { kind, path } => .Stuck("The tests could not run: $path: $kind")
        SandboxError.BadPath => .Stuck("The tests could not run: a folder name has a character the sandbox cannot accept")
    }
}
````

Create `pkg/engine/flow.blood`:

````blood
/// Moves tasks through the stations the engine owns. Every step is checked by the rules, then stored.
namespace hades.engine

/// Checks `body` against the rules and stores it. Nothing is stored if a rule is broken.
pub fn record(device: str, t: hades.core.Task, by: hades.core.Actor, body: hades.core.Body) -> hades.core.Task needs { sql.Db, std.sys.Clock } fails { sql.Error, hades.core.RuleError } {
    let e = hades.core.Event {
        event_id: "", task_id: t.id.clone(), actor: by.clone(), at_ms: 0, version: hades.core.EVENT_VERSION, body: body.clone()
    }
    let next = hades.core.apply(.Some(t.clone()), e)?
    let _ = append(device, t.id, by, body)?
    next
}

pub struct Advanced {
    pub task: hades.core.Task
    /// Set when the task cannot move until the person does something outside Hades.
    pub waiting: str = ""
}

priv fn pause(device: str, t: hades.core.Task, reason: str) -> Advanced needs { sql.Db, std.sys.Clock } fails { sql.Error, hades.core.RuleError } {
    Advanced { task: record(device, t, hades.core.engine(), .Paused(reason.clone()))? }
}

priv fn advance_test(device: str, w: Workspace, t: hades.core.Task, toolchains: Vec<str>) -> Advanced needs { sql.Db, std.sys.Process, std.sys.Clock, std.sys.Env } fails { sql.Error, hades.core.RuleError } {
    let running = record(device, t, hades.core.engine(), .StationStarted(.Test))?
    match run_tests(w, running, toolchains) {
        .Stuck(reason) => pause(device, running, reason)?
        .Finished { exit_code, output } => Advanced {
            task: record(device, running, hades.core.engine(), .TestFinished { commit: t.head.clone(), exit_code, output: output.clone() })?
        }
    }
}

priv enum MergeStep { Sync(Synced), Land(Landed), Stuck { reason: str } }

/// Git work only, so that a git failure pauses the task and a store failure does not get here.
priv fn merge_step(w: Workspace, t: hades.core.Task) -> MergeStep needs { std.sys.Process, std.sys.Clock, std.sys.Env } {
    try {
        if mismatch(w, t.head)? is .Some(reason) { return .Stuck(reason.clone()) }
        let synced = sync_base(w, t.base_branch)?
        if synced != .UpToDate || t.merge_commit.is_empty() { return .Sync(synced) }
        .Land(land(t.repo, t.base_branch, t.merge_commit)?)
    } catch {
        GitError.Failed { command, detail } => .Stuck("The merge could not finish: git $command: $detail")
        std.sys.IoError { kind, path } => .Stuck("The merge could not finish: $path: $kind")
    }
}

priv fn advance_merge(device: str, w: Workspace, t: hades.core.Task) -> Advanced needs { sql.Db, std.sys.Process, std.sys.Clock, std.sys.Env } fails { sql.Error, hades.core.RuleError } {
    let me = hades.core.engine()
    match merge_step(w, t) {
        .Stuck(reason) => pause(device, t, reason)?
        .Sync(.UpToDate) => Advanced { task: t.clone() }
        .Sync(.Merged(c)) => Advanced { task: record(device, t, me, .Committed(c.clone()))? }
        .Sync(.Conflict(files)) => Advanced {
            task: record(device, t, me, .Rejected { station: .Merge, reason: "${t.base_branch} conflicts with this task in: ${std.text.join(files, ", ")}" })?
        }
        .Land(.Done) => Advanced { task: record(device, t, me, .Merged(t.merge_commit.clone()))? }
        .Land(.Waiting(reason)) => Advanced { task: t.clone(), waiting: reason.clone() }
        // The branch moved between the two checks. The next call merges it in.
        .Land(.BaseMoved) => Advanced { task: t.clone(), waiting: "${t.base_branch} just moved. Trying again." }
    }
}

/// Does the engine's next piece of work on a task, if there is any. Call it after every event.
pub fn advance(device: str, w: Workspace, t: hades.core.Task, toolchains: Vec<str>) -> Advanced needs { sql.Db, std.sys.Process, std.sys.Clock, std.sys.Env } fails { sql.Error, hades.core.RuleError } {
    if t.status is .Queued && t.station is .Test { return advance_test(device, w, t, toolchains)? }
    if t.status is .Queued | .WaitingForPerson && t.station is .Merge { return advance_merge(device, w, t)? }
    Advanced { task: t.clone() }
}

pub struct Networked { pub task: hades.core.Task, pub end: RunEnd }

/// Runs the one command a person allowed to use the network. The approval is spent first, so a
/// crash cannot make it count twice.
pub fn run_networked(
    device: str, w: Workspace, t: hades.core.Task, toolchains: Vec<str>, on_output: [u8] -> bool,
) -> Networked needs { sql.Db, std.sys.Process, std.sys.Clock } fails { sql.Error, hades.core.RuleError, std.sys.IoError, SandboxError } {
    let command = t.network_allowed.clone()
    let used = record(device, t, hades.core.engine(), .NetworkUsed(command.clone()))?
    let policy = SandboxPolicy { network: .Full, ..policy_of(w, t, toolchains) }
    let end = run_sandboxed(policy, command, COMMAND_TIMEOUT_NS, on_output)?
    Networked { task: used, end }
}
````

- [ ] **Step 4: Run the tests and lint, at the same time**

Run: `blood test pkg/engine & blood lint pkg/core pkg/engine pkg/proofs & wait`
Expected: `ok` with `failed=0` and `refused=0`, and `ok: 0 lint findings`.

- [ ] **Step 5: Commit**

```bash
git add pkg/engine/flow_tests.blood pkg/engine/testrun.blood pkg/engine/flow.blood
git commit -m "feat: run the test and merge stations"
```

### Task 7: Recovery at startup

**Files:**
- Create: `pkg/engine/recover.blood`
- Test: `pkg/engine/recover_tests.blood`

**Interfaces:**
- Consumes: `record`, `set_aside`, `recorded_actor`, `is_merging` and `task_ids`
- Produces:
  - `recover(device: str, w: Workspace, t: hades.core.Task) -> hades.core.Task`. Call it once per task at startup, before `advance`.

A crash can fall between a git change and its event. At startup `recover` compares the two. It records a commit or merge that happened, pauses on anything it cannot explain, and pauses work that was cut off. It never runs a command again.

- [ ] **Step 1: Write the failing tests**

Create `pkg/engine/recover_tests.blood`:

````blood
/// Startup recovery: every gap between a git change and its event.
namespace hades.engine

test "recovery records a commit that was made just before a crash" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "true")?
        std.sys.write_text("${r.w.worktree}/b.txt", "b\n")?
        let c = commit_work(r.w, r.t.base_commit, "Work", builder())? ?? ""
        let t = recover("dev", r.w, r.t)?
        assert t.station == .Test && t.head == c && t.authors == [builder()]
        assert recover("dev", r.w, t)? == t
    }
}

test "recovery records a merge that landed just before a crash" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "true")?
        let t = approve_merge(test_and_review(r, build(r, r.t, "b.txt", "b\n")?)?)?
        assert recover("dev", r.w, t)? == t
        assert land(t.repo, "main", t.merge_commit)? == .Done
        assert recover("dev", r.w, t)?.status == .Merged
    }
}

test "recovery pauses interrupted work and cleans up a cut-off test run" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "true")?
        let t = record("dev", build(r, r.t, "b.txt", "b\n")?, hades.core.engine(), .StationStarted(.Test))?
        std.sys.write_text("${r.w.worktree}/half.txt", "half\n")?
        let paused = recover("dev", r.w, t)?
        assert paused.status == .Paused && r.w.is_clean()?
        let resumed = record("dev", paused, hades.core.person("pat"), .Resumed(""))?
        assert advance("dev", r.w, resumed, [])?.task.station == .Review
    }
}

test "recovery pauses on a commit nobody recorded" {
    provide { Flow } {
        let tmp = std.r#test.TempDir.with_prefix("hades-flow")?
        defer std.r#test.TempDir.close_quiet(move tmp)
        let r = make_rig(tmp.path(), "true")?
        r.lab.run("cd '${r.w.worktree}'; echo x > x.txt; git add .; git commit -qm stray")?
        let t = recover("dev", r.w, r.t)?
        assert t.status == .Paused && t.last_reason.contains("the log says")
    }
}
````

- [ ] **Step 2: Run them and see them fail**

Run: `blood test pkg/engine`
Expected: the summary line shows `refused` above 0, naming `recover`.

- [ ] **Step 3: Write the implementation**

Create `pkg/engine/recover.blood`:

````blood
/// Startup check: compares git with the log and never repeats a command.
namespace hades.engine

priv enum Found {
    Same
    /// A commit by this actor was made but never recorded.
    Unrecorded { commit: str, by: hades.core.Actor }
    /// The approved merge reached the base branch but was never recorded.
    Landed
    Odd { reason: str }
}

/// Looks at git, and clears away what an interrupted test run or merge left in the worktree.
priv fn inspect(w: Workspace, t: hades.core.Task) -> Found needs { std.sys.Process, std.sys.Clock, std.sys.Env } fails { std.sys.IoError, GitError } {
    let p = w.place()
    if !t.merge_commit.is_empty() && git_asks(p, ["merge-base", "--is-ancestor", t.merge_commit.clone(), "refs/heads/${t.base_branch}"])? { return .Landed }
    let known = if t.head.is_empty() { t.base_commit.clone() } else { t.head.clone() }
    let actual = commit_id(p, "HEAD")?
    if actual == known {
        let testing = t.station is .Test && t.status is .Running
        if testing || (t.station is .Merge && is_merging(p)?) { let _ = set_aside(w)? }
        return .Same
    }
    let by = recorded_actor(w, actual)?
    if by is .Some(a) { return .Unrecorded { commit: actual, by: a.clone() } }
    // A person building in the worktree may commit by hand; it is recorded when they submit.
    if t.station is .Build && t.owner_of(.Build).kind is .Person { return .Same }
    .Odd("The task branch is at $actual, but the log says $known.")
}

/// Whether a command the engine started was cut off. A person's own work is not.
priv fn was_interrupted(t: hades.core.Task) -> bool {
    let asking = !t.network_asked.is_empty() || !t.network_allowed.is_empty()
    asking || (t.status is .Running && !(t.owner_of(t.station).kind is .Person))
}

/// Brings one task's log up to date with git. Call once at startup, before `advance`.
pub fn recover(device: str, w: Workspace, t: hades.core.Task) -> hades.core.Task needs { sql.Db, std.sys.Process, std.sys.Clock, std.sys.Env } fails { sql.Error, hades.core.RuleError } {
    if t.is_finished() || t.status is .Paused { return t.clone() }
    let me = hades.core.engine()
    let found = try { inspect(w, t)? } catch {
        GitError.Failed { command, detail } => .Odd("The worktree could not be checked: git $command: $detail")
        std.sys.IoError { kind, path } => .Odd("The worktree could not be checked: $path: $kind")
    }
    match found {
        .Landed => record(device, t, me, .Merged(t.merge_commit.clone()))?
        .Odd(reason) => record(device, t, me, .Paused(reason.clone()))?
        .Unrecorded { commit, by } => {
            let body: hades.core.Body = .Committed(commit.clone())
            try { record(device, t, by, body)? } catch {
                hades.core.RuleError.WrongStation | hades.core.RuleError.WrongActor | hades.core.RuleError.NotReady => {
                    record(device, t, me, .Paused("The task branch has a commit the log does not expect: $commit."))?
                }
                _ => ?
            }
        }
        .Same => if was_interrupted(t) { record(device, t, me, .Paused("Interrupted when Hades stopped."))? } else { t.clone() }
    }
}
````

- [ ] **Step 4: Run the tests and lint, at the same time**

Run: `blood test pkg/engine & blood lint pkg/core pkg/engine pkg/proofs & wait`
Expected: `ok` with `failed=0` and `refused=0`, and `ok: 0 lint findings`.

- [ ] **Step 5: Commit**

```bash
git add pkg/engine/recover_tests.blood pkg/engine/recover.blood
git commit -m "feat: recover tasks after a crash"
```

### Task 8: Record the results

**Files:**
- Modify: `docs/superpowers/specs/2026-12-23-hades-step-1-design.md`

**Interfaces:**
- Consumes: Tasks 1 to 7
- Produces: a spec that matches what was built

- [ ] **Step 1: Run everything once more, at the same time**

Run: `blood test pkg/core pkg/engine & blood lint pkg/core pkg/engine pkg/proofs & wait; blood check; sh scripts/prove-store.sh 20`
Expected: all tests pass, `ok: 0 lint findings`, `ok: check`, and a last line that starts `ok: 20 kills` and ends `none lost`.

- [ ] **Step 2: Check that the tests notice a broken safeguard**

In `pkg/engine/recover.blood` change `if was_interrupted(t)` to `if false`, then run `blood test pkg/engine`.
Expected: `failed=1`. Run `git checkout pkg/engine/recover.blood` to undo it.

- [ ] **Step 3: Update the spec**

In section 8, after the Network paragraph, add:

```markdown
A project can also be allowed to use `127.0.0.1`, for test suites that start a server.
It is off by default and only a person can turn it on, because it reaches every server
on the Mac, including databases.
```

In section 13, replace the line that says a test suite cannot open a server on `127.0.0.1` with:

```markdown
- A test suite can open a server on `127.0.0.1` only if the person allows it for the task.
- A sandboxed command cannot read the repository's git folder or create a repository
  inside the worktree.
```

Read the lines around it first, and keep the sentence before and after it intact.

- [ ] **Step 4: Commit**

```bash
git add docs/superpowers/specs/2026-12-23-hades-step-1-design.md
git commit -m "docs: record plan 2 results"
```

- [ ] **Step 5: Stop and report**

Report the test counts and anything that differed from this plan. Do not start plan 3.
