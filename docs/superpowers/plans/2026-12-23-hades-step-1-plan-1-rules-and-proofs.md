# Hades step 1, plan 1: line rules and risk proofs

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the tested rules of the factory line, and prove the four riskiest assumptions in the spec before anything depends on them.

**Architecture:** `hades.core` holds pure event types and the fold from events to task state. `hades.engine` holds everything that touches the system: a streaming process runner, the macOS sandbox and an append-only SQLite log. `hades.proofs` holds two small programs that stress the store and the UI on a real Mac.

**Tech Stack:** Blood 0.0.21, Blood's `sql`, `sql.sqlite`, `ui` and `ui.app` packages, macOS `sandbox-exec` and `sqlite3`.

**Spec:** `docs/superpowers/specs/2026-12-23-hades-step-1-design.md`

## Global Constraints

- Blood toolchain is pinned to `0.0.21`.
- macOS 15 or newer on Apple Silicon.
- `hades.core` has `caps: []`. Dependencies point one way: `app -> engine -> core`.
- State values are never mutated in place. A rule returns a new `Task`.
- The event log is insert-only. There is no update or delete path in the application.
- Agent commands never run outside the sandbox, and there is no unsandboxed fallback.
- No API keys, network calls or provider code in this plan.
- Files stay under 800 lines and functions under 50.

## Before you start

- Put Blood on your path in every shell: `export PATH="$HOME/.blood/bin:$PATH"`. `blood --version` must print `0.0.21`.
- Read `~/.cache/blood-src/blood/skills/blood/SKILL.md`. Blood is new, so do not guess its syntax.
- Always name packages when linting. A bare `blood lint` also lints every downloaded package and takes minutes. `blood lint pkg/core` takes about a second.
- Do not run two `blood build` commands in this project at once: one stops with `source was superseded`. Running tests and lint together is fine.
- Blood reports a missing definition as `refused`, not as a failed test.

## The four plans for step 1

The spec covers several subsystems, so it is built in four plans. Each one ends with something that works. Plans 2 to 4 are written in full when the plan before them is done, because their code depends on what it settles.

| Plan | Delivers | Spec sections |
|---|---|---|
| **1. Rules and proofs** (this one) | Line rules, process runner, sandbox, event log, UI proof | 3, 4, 5, 6 (time limit), 8 (sandbox), 13 |
| **2. Git and gates** | Worktrees, engine commits, test runs, merging, one-off network approval, crash recovery | 8 (network, Git), 9, 11 |
| **3. Agents** | Claude and OpenAI-compatible adapters over `curl`, tools, limits, steering, key redaction, and a full line driven by a scripted model | 6, 7, 12 |
| **4. Desktop app** | The three panes, settings, Keychain, and one live check per provider | 7 (keys), 10, 12 |

## Files

| File | Responsibility |
|---|---|
| `workspace.blood` | Members, pinned toolchain, capability grants |
| `pkg/core/types.blood` | Event, actor, station and task types |
| `pkg/core/line.blood` | Every rule of the line, and replay |
| `pkg/engine/proc.blood` | Run a child process and stream its output |
| `pkg/engine/sandbox.blood` | Build the sandbox profile and run commands in it |
| `pkg/engine/store.blood` | Append and load events |
| `pkg/proofs/crash_writer.blood`, `scripts/prove-store.sh` | Kill a writer repeatedly and check nothing is lost |
| `pkg/proofs/stream_window.blood` | Stream a process into a window beside a large diff |

---

### Task 1: Line rules

**Files:**
- Create: `.gitignore`, `workspace.blood`, `pkg/core/package.blood`, `pkg/core/types.blood`, `pkg/core/line.blood`
- Test: `pkg/core/line_tests.blood`

**Interfaces:**
- Consumes: nothing
- Produces:
  - Types `Actor`, `ActorKind`, `Station`, `Status`, `PlanStep`, `Body`, `Event`, `Task`, `RuleError`, all in `hades.core`
  - `person(id: str) -> Actor`, `agent(id: str) -> Actor`, `engine() -> Actor`
  - `Task.owner_of(t: Task, s: Station) -> Actor`, `Task.is_finished(t: Task) -> bool`
  - `apply(prev: Option<Task>, e: Event) -> Task fails { RuleError }`
  - `replay(events: Vec<Event>) -> Task fails { RuleError }`
  - Constants `EVENT_VERSION: u64 = 1` and `MAX_ROUNDS: u64 = 3`

The last test runs 200 random tasks and checks that every merge was of a commit that was tested and approved by a person. It also asserts that enough merges happened, because an earlier draft almost never reached Merge and so passed even with the rule removed.

- [ ] **Step 1: Write the failing test**

Create `.gitignore`:

````text
.blood/
````

Create `workspace.blood`:

````blood
Workspace {
    members: ["pkg/*"]
    toolchain: "0.0.21"
}
````

Create `pkg/core/package.blood`:

````blood
/// Pure rules for the factory line: event types and the fold from events to task state.
Package {
    name: "hades.core"
    caps: []
}
````

Create `pkg/core/line_tests.blood`:

````blood
/// Line rules: the happy path, every gate, rework, and replay.
namespace hades.core

priv fn ev(by: Actor, body: Body) -> Event {
    Event { event_id: "d:1", task_id: "t1", actor: by.clone(), at_ms: 0, version: EVENT_VERSION, body: body.clone() }
}

priv fn me() -> Actor { person("me") }

priv fn created() -> Event {
    ev(me(), .TaskCreated { title: "Add flag", base_branch: "main", base_commit: "b0" })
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
    es.push(ev(engine(), .TestFinished { commit: c.clone(), exit_code: 0 }))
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
    es.push(ev(engine(), .TestFinished { commit: "c1", exit_code: 0 }))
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
        es.push(ev(engine(), .TestFinished { commit: c.clone(), exit_code: 1 }))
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
        .Test => ev(engine(), .TestFinished { commit: c.clone(), exit_code: 0 })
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
        3 => ev(who, .TestFinished { commit: c, exit_code: 1 })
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
                .TestFinished { commit: c, exit_code } => if exit_code == 0 { tested = c.clone() }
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

- [ ] **Step 2: Run it and see it fail**

Run: `blood test pkg/core`
Expected: a non-zero exit with `refused` in the output, because `Actor` does not exist yet.

- [ ] **Step 3: Write the implementation**

Create `pkg/core/types.blood`:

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
    TaskCreated { title: str, base_branch: str, base_commit: str }
    OwnerChanged { station: Station, owner: Actor }
    StationStarted { station: Station }
    SpecSubmitted { goal: str, criteria: Vec<str>, test_command: str }
    PlanSubmitted { steps: Vec<PlanStep> }
    Committed { commit: str }
    TestFinished { commit: str, exit_code: i64 }
    Approved { station: Station, commit: str }
    Rejected { station: Station, reason: str }
    Merged { commit: str }
    Paused { reason: str }
    Resumed { note: str }
    Cancelled { reason: str }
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
    pub base_branch: str
    pub base_commit: str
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

Create `pkg/core/line.blood`:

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

priv fn require(ok: bool, e: RuleError) fails { RuleError } {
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
        .TaskCreated { title, base_branch, base_commit } => {
            require(e.actor.kind is .Person, .WrongActor)?
            require(!title.trim().is_empty() && !base_branch.is_empty() && !base_commit.is_empty(), .EmptyValue)?
            Task { id: e.task_id.clone(), title: title.clone(), base_branch: base_branch.clone(), base_commit: base_commit.clone() }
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
        .TestFinished { commit: c, exit_code } => {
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
        .Paused { reason } => Task { status: .Paused, last_reason: reason.clone(), ..t.clone() }
        .Resumed { .. } => t.clone()
        .Cancelled { reason } => {
            require(by.kind is .Person, .WrongActor)?
            Task { status: .Cancelled, last_reason: reason.clone(), ..t.clone() }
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
                    .Cancelled { .. } | .OwnerChanged { .. } => {}
                    _ => fail .TaskPaused
                }
            }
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

- [ ] **Step 4: Run the tests and lint**

Run these at the same time: `blood test pkg/core` and `blood lint pkg/core`
Expected: `passed=12 failed=0` and `ok: 0 lint findings`.

Then check that the tests bite. In `pkg/core/line.blood`, change `require(c == t.merge_commit, .StaleCommit)?` to `require(true, .StaleCommit)?` and run `blood test pkg/core`. Expected: `failed=1`. Undo the change and run it again. Expected: `passed=12 failed=0`.

- [ ] **Step 5: Commit**

```bash
git add .gitignore workspace.blood pkg/core
git commit -m "feat: add factory line rules"
```

---

### Task 2: Streaming process runner

**Files:**
- Create: `pkg/engine/package.blood`, `pkg/engine/proc.blood`
- Test: `pkg/engine/proc_tests.blood`

**Interfaces:**
- Consumes: nothing
- Produces, in `hades.engine`:
  - `RunSpec { program, args, cwd = "", env = [], stdin = "", timeout_ns = 0 }`
  - `RunEnd`: `Exited { code: u8 }`, `Signaled { number: u8 }`, `Stopped`, `TimedOut`, `Lost`
  - `run_streaming(spec: RunSpec, on_output: [u8] -> bool) -> RunEnd needs { std.sys.Process, std.sys.Clock } fails { std.sys.IoError }`

`on_output` is also called with no bytes about every 50 ms, so a caller can stop a silent child by returning `false`. Stopping kills the whole process group. The environment is never inherited.

- [ ] **Step 1: Write the failing test**

Create `pkg/engine/package.blood`:

````blood
/// Everything that touches the system: processes, the sandbox and the event store.
Package {
    name: "hades.engine"
    caps: [.Clock, .Fs, .Process]
    test_caps: [.Env]
}
````

Create `pkg/engine/proc_tests.blood`:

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

test "a failing exit code is reported" {
    provide { std.sys.SystemProcess, std.sys.Clock.Live } {
        assert run_streaming(sh("exit 7")) { _ => true }? == .Exited(7)
    }
}
````

- [ ] **Step 2: Run it and see it fail**

Run: `blood test pkg/engine`
Expected: a non-zero exit with `refused` in the output, because `RunSpec` does not exist yet.

- [ ] **Step 3: Write the implementation**

Create `pkg/engine/proc.blood`:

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

/// Streams stdout and stderr, merged, to `on_output`. It is also called with no bytes about
/// every 50 ms while the child is quiet. Returning `false` kills the child and its whole group.
pub fn run_streaming(spec: RunSpec, on_output: [u8] -> bool) -> RunEnd needs { std.sys.Process, std.sys.Clock } fails { std.sys.IoError } {
    let cmd = std.sys.command(spec.program)
    for a in spec.args { std.sys.arg(mut cmd, a) }
    cmd.cwd = spec.cwd.clone()
    cmd.env = .Some(spec.env.clone())
    cmd.timeout_ns = spec.timeout_ns
    let opts = std.sys.SpawnOptions { stderr: .MergeStdout, ..std.sys.SpawnOptions.piped() }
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

- [ ] **Step 4: Run the tests and lint**

Run these at the same time: `blood test pkg/engine` and `blood lint pkg/engine`
Expected: `passed=5 failed=0` and `ok: 0 lint findings`.

- [ ] **Step 5: Commit**

```bash
git add pkg/engine
git commit -m "feat: add streaming process runner"
```

---

### Task 3: Sandbox

**Files:**
- Create: `pkg/engine/sandbox.blood`
- Test: `pkg/engine/sandbox_tests.blood`

**Interfaces:**
- Consumes: `RunSpec`, `RunEnd` and `run_streaming` from Task 2
- Produces, in `hades.engine`:
  - `SandboxPolicy { worktree, private_dir, worktree_writable = true, toolchains = [], network = false }`
  - `SandboxError.BadPath` and `SANDBOX_PATH: str`
  - `sandbox_profile(p: SandboxPolicy) -> str fails { SandboxError }`
  - `run_sandboxed(p: SandboxPolicy, script: str, timeout_ns: u64, on_output: [u8] -> bool) -> RunEnd needs { std.sys.Process, std.sys.Clock } fails { std.sys.IoError, SandboxError }`

Both paths must be real paths. macOS checks the resolved path, so `/tmp/x` matches nothing and `/private/tmp/x` works.

These tests run real commands. The escape scripts only touch a temporary folder, and one tests that a dummy Keychain item called `hades-probe` cannot be created. The control test shows that the harmless scripts succeed outside the sandbox, so a block means the sandbox did it.

Known limits, to keep in mind for plan 2:

- With no network, a test suite cannot open a server on `127.0.0.1`.
- A command can still read the names of the person's running background jobs through `launchctl`. It cannot create or stop one.
- Tools that start their own `sandbox-exec`, such as `swift build`, need their own sandbox turned off.

- [ ] **Step 1: Write the failing test**

Create `pkg/engine/sandbox_tests.blood`:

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

- [ ] **Step 2: Run it and see it fail**

Run: `blood test pkg/engine`
Expected: a non-zero exit with `refused` in the output, because `SandboxPolicy` does not exist yet.

- [ ] **Step 3: Write the implementation**

Create `pkg/engine/sandbox.blood`:

````blood
/// Builds the macOS sandbox profile that every agent command and test run uses.
/// `sandbox-exec` is deprecated by Apple; this file is the only place that knows about it.
namespace hades.engine

pub struct SandboxPolicy {
    /// Real path of the task's worktree, with symlinks resolved.
    pub worktree: str
    /// Real path of the task's private folder, used as `HOME` and `TMPDIR`.
    pub private_dir: str
    /// Planner and reviewer agents cannot write to the worktree.
    pub worktree_writable: bool = true
    /// Extra read-only toolchain folders chosen by the person.
    pub toolchains: Vec<str> = []
    /// One approved command may use the network. See `run_sandboxed`.
    pub network: bool = false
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

pub fn sandbox_profile(p: SandboxPolicy) -> str fails { SandboxError } {
    let out = BASE.clone()
    for r in READABLE { out.push("(allow file-read* (subpath ${quoted(r)?}))\n") }
    for r in p.toolchains { out.push("(allow file-read* (subpath ${quoted(r)?}))\n") }
    let wt = quoted(p.worktree)?
    let home = quoted(p.private_dir)?
    out.push("(allow file-read* file-write* (subpath $home))\n")
    out.push("(allow file-read* (subpath $wt))\n")
    if p.worktree_writable { out.push("(allow file-write* (subpath $wt))\n") }
    out.push("(deny file-write* (subpath ${quoted("${p.worktree}/.git")?}))\n")
    out.push(if p.network { "(allow network*)\n(allow system-socket)\n" } else { "(deny network*)\n" })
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

- [ ] **Step 4: Run the tests and lint**

Run these at the same time: `blood test pkg/engine` and `blood lint pkg/engine`
Expected: `passed=10 failed=0` and `ok: 0 lint findings`.

Then run `launchctl list | grep hades.probe`. Expected: no output.

If "escapes are blocked" fails, stop and report it. Do not loosen the test.

- [ ] **Step 5: Commit**

```bash
git add pkg/engine
git commit -m "feat: add deny-by-default command sandbox"
```

---

### Task 4: Event log

**Files:**
- Create: `pkg/engine/store.blood`, `pkg/proofs/package.blood`, `pkg/proofs/crash_writer.blood`, `scripts/prove-store.sh`
- Modify: `workspace.blood`, `pkg/engine/package.blood`
- Test: `pkg/engine/store_tests.blood`

**Interfaces:**
- Consumes: `hades.core.Event`, `Body`, `Actor`, `EVENT_VERSION` and `replay` from Task 1
- Produces, in `hades.engine`:
  - `open_store() needs { sql.Db, sql.sqlite.Sqlite } fails { sql.Error }`, called once inside `provide { sql.sqlite.Open(path, .{}) }`
  - `append(device: str, task_id: str, actor: hades.core.Actor, body: hades.core.Body) -> hades.core.Event needs { sql.Db, std.sys.Clock } fails { sql.Error }`
  - `load(task_id: str) -> Vec<hades.core.Event> needs { sql.Db } fails { sql.Error, StoreError }`
  - `StoreError.Unreadable { event_id: str }`

`append` does not check line rules. Callers run `hades.core.apply` first and append only if it succeeds.

- [ ] **Step 1: Write the failing test**

Replace the contents of `workspace.blood`:

````blood
Workspace {
    members: ["pkg/*"]
    toolchain: "0.0.21"
    grants: [Grant { via: ["sql.sqlite", "bsqlite"], caps: [.Clock, .Fs, .Stdio] }]
}
````

Replace the contents of `pkg/engine/package.blood`:

````blood
/// Everything that touches the system: processes, the sandbox and the event store.
Package {
    name: "hades.engine"
    caps: [.Clock, .Fs, .Process, .Stdio]
    test_caps: [.Env]
    deps: [
        Dep { name: "hades.core" }
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "sql.sqlite", source: .Blood, caps: [.Clock, .Fs, .Stdio] }
    ]
}
````

Run: `blood pkg lock`
Expected: `pkg: 3 verified dependencies`.

Create `pkg/engine/store_tests.blood`:

````blood
/// The event log: order, reopening, and refusing what it cannot read.
namespace hades.engine

priv fn me() -> hades.core.Actor { hades.core.person("me") }

priv fn new_task() -> hades.core.Body {
    .TaskCreated { title: "It's \"quoted\" 🩸", base_branch: "main", base_commit: "b0" }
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

- [ ] **Step 2: Run it and see it fail**

Run: `blood test pkg/engine`
Expected: a non-zero exit with `refused` in the output, because `open_store` does not exist yet.

- [ ] **Step 3: Write the implementation**

Create `pkg/engine/store.blood`:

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
````

- [ ] **Step 4: Run the tests and lint**

Run these at the same time: `blood test pkg/engine` and `blood lint pkg/engine`
Expected: `passed=13 failed=0` and `ok: 0 lint findings`.

- [ ] **Step 5: Commit**

```bash
git add workspace.blood package.lock pkg/engine
git commit -m "feat: add append-only event log"
```

- [ ] **Step 6: Write the crash proof**

Create `pkg/proofs/package.blood`:

````blood
/// Programs that prove the riskiest assumptions on a real Mac. Not part of the app.
Package {
    name: "hades.proofs"
    deps: [
        Dep { name: "hades.core" }
        Dep { name: "hades.engine", caps: [.Clock, .Fs, .Process, .Stdio] }
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "sql.sqlite", source: .Blood, caps: [.Clock, .Fs, .Stdio] }
        Dep { name: "ui", source: .Blood, allow_ffi: true, allow_callbacks: ["blood_ui_live_relayout_cb"] }
        Dep { name: "ui.app", source: .Blood, allow_ffi: true }
    ]
}
````

Create `pkg/proofs/crash_writer.blood`:

````blood
/// Test program: appends events forever and prints each ID once it is durable.
/// `scripts/prove-store.sh` kills it at a random moment and checks nothing was lost.
namespace hades.proofs.crash_writer

pub fn main() needs { std.sys.Env, std.sys.Fs, std.sys.Clock, std.sys.Stdio } fails { sql.Error, std.sys.IoError } {
    let args = std.os.args()
    let path = if args.len() > 0 { args[0].clone() } else { "crash.db" }
    let pad = "x".repeat(2000)
    provide { sql.sqlite.Open(path, .{}) } {
        hades.engine.open_store()?
        for i in 0..1_000_000u64 {
            let e = hades.engine.append("dev", "t1", hades.core.engine(), .Paused("$i $pad"))?
            std.sys.Stdio.write_out("${e.event_id}\n")?
        }
    }
}
````

Create `scripts/prove-store.sh`:

````sh
#!/bin/sh
# Kills the event writer at random moments and checks that every event it reported survived.
set -eu
rounds=${1:-20}
dir=$(mktemp -d "${TMPDIR:-/tmp}/hades-crash.XXXXXX")
trap 'rm -rf "$dir"' EXIT
blood build hades.proofs.crash_writer.main -o "$dir/writer" >/dev/null
db="$dir/crash.db"
i=0
last=0
while [ "$i" -lt "$rounds" ]; do
    i=$((i + 1))
    "$dir/writer" "$db" > "$dir/acked" 2> "$dir/err" &
    pid=$!
    sleep "0.$((i * 37 % 90 + 10))"
    kill -9 "$pid" 2>/dev/null || { echo "writer died early:"; cat "$dir/err"; exit 1; }
    wait "$pid" 2>/dev/null || true
    # Only complete lines count: the last one may be cut short by the kill.
    acked=$(awk -F: 'END { if (NR) print $2 }' "$dir/acked")
    [ -n "$acked" ] && last=$acked
    # The system sqlite3 reads the file, so Blood's SQLite is not marking its own work.
    check=$(/usr/bin/sqlite3 "$db" 'PRAGMA integrity_check;')
    count=$(/usr/bin/sqlite3 "$db" 'SELECT count(*) FROM events;')
    max=$(/usr/bin/sqlite3 "$db" 'SELECT coalesce(max(seq), 0) FROM events;')
    [ "$check" = ok ] || { echo "round $i: integrity: $check"; exit 1; }
    [ "$count" = "$max" ] || { echo "round $i: gap: count=$count max=$max"; exit 1; }
    [ "$max" -ge "$last" ] || { echo "round $i: lost events: reported=$last stored=$max"; exit 1; }
done
echo "ok: $rounds kills, $max events, none lost"
````

The script kills the writer with `kill -9` and reads the file with the system's `sqlite3`, so Blood's SQLite does not mark its own work. It covers a crash of the app. It cannot cover a power cut, which relies on `synchronous = FULL` and `fullfsync = ON`.

- [ ] **Step 7: Run the crash proof**

Run: `blood pkg lock && sh scripts/prove-store.sh 20`
Expected, in under a minute: `ok: 20 kills, N events, none lost`.

- [ ] **Step 8: Commit**

```bash
git add package.lock pkg/proofs scripts/prove-store.sh
git commit -m "test: prove the event log survives crashes"
```

---

### Task 5: Streaming into a responsive window

**Files:**
- Create: `pkg/proofs/stream_window.blood`

**Interfaces:**
- Consumes: `run_streaming` from Task 2, and `pkg/proofs/package.blood` from Task 4
- Produces: the pattern plan 4 uses. A worker task runs the engine and sends text through a `std.sync.Channel`. The window drains the channel on a 16 ms tick.

The program opens a real window for 8 seconds, so it needs a logged-in Mac. It streams a child process on the left and scrolls a 50,000-line diff on the right. It exits with 1 if nothing arrived or if two ticks were ever 100 ms or more apart. It measures the UI thread, not what the GPU put on screen, so look at the window too.

- [ ] **Step 1: Write the proof program**

Create `pkg/proofs/stream_window.blood`:

````blood
/// Proof program: a live child process streams into a window beside a 50,000-line diff.
/// It scrolls the diff on every tick, runs for eight seconds, then prints the longest gap
/// between ticks. A blocked UI thread shows up as a long gap.
namespace hades.proofs.stream_window

priv const DIFF_LINES: u64 = 50_000
priv const LINE_H: f32 = 18.0
priv const RUN_NS: u64 = 8_000_000_000

@derive(Copy, Eq)
pub enum Msg { Tick }

pub struct State {
    pub diff: ui.VList
    pub tail: Vec<str> = []
    pub received: u64 = 0
    pub ticks: u64 = 0
    pub last_ns: u64 = 0
    pub worst_ns: u64 = 0
}

priv fn new_state() -> State {
    let heights: Vec<i64> = []
    let heads: Vec<bool> = []
    for _ in 0..DIFF_LINES {
        heights.push(ui.engine.units(LINE_H))
        heads.push(false)
    }
    State { diff: ui.VList.from(DIFF_LINES, 0, heights, heads, 640.0, 200.0) }
}

priv fn draw(s: State, mut v: ui.View<Msg>) {
    let t = ui.Theme.dark()
    let root = v.style(ui.Style { bg: .Some(t.bg), pad: ui.Insets.all(12.0) })
    let added = v.style(ui.Style { color: .Some(t.accent) })
    let at = s.diff.shown()
    v.row("root", ui.Box { h: .Fill, gap: 12.0, style: root }) { mut v =>
        v.col("session", ui.Box { w: .Fixed(420.0), h: .Fill }) { mut v =>
            v.text("count", "${s.received} bytes received", ui.StyleId.none())
            for i in 0..s.tail.len() {
                v.row_ix(i, ui.Box {}) { mut v => v.label(s.tail[i]) }
            }
        }
        v.list("diff", ui.Box { h: .Fill }, at) { mut v =>
            for r in at.first..at.end {
                v.row_ix(r, ui.Box { h: .Fixed(LINE_H) }) { mut v =>
                    v.text("l", "+ ${r}  let value_${r} = compute(${r})", if r % 3 == 0 { added } else { ui.StyleId.none() })
                }
            }
        }
    }
}

/// Keeps the last 30 lines of output.
priv fn take_output(mut s: State, text: str) {
    s.received += text.len()
    for l in text.lines() { s.tail.push(l.clone()) }
    if s.tail.len() > 30 { s.tail = s.tail.slice(s.tail.len() - 30, s.tail.len()) }
}

priv fn produce(ch: std.sync.Channel<str>) needs { std.sys.Process, std.sys.Clock } {
    let spec = hades.engine.RunSpec {
        program: "/bin/sh"
        args: ["-c", "i=0; while :; do i=$$((i+1)); echo \"token $$i of the streamed reply\"; [ $$((i % 20)) = 0 ] && sleep 0.01; done"]
        env: ["PATH=/usr/bin:/bin"]
        timeout_ns: RUN_NS
    }
    let end = try {
        Option.Some(hades.engine.run_streaming(spec) { out =>
            out.len() == 0 || ch.try_send(std.text.from_utf8_lossy(out)) is .Ok(_)
        }?)
    } catch { std.sys.IoError { .. } => .None }
    if end is .None { let _ = ch.try_send("child failed to start\n") }
}

pub fn main() -> u8 {
    provide { ui.WindowHost, std.sys.SystemProcess, std.sys.Clock.Live, std.sys.SystemStdio, std.tasks.Tasks = std.tasks.PoolTasks } {
        let ch = std.sync.Channel.new<str>(0)
        let state = new_state()
        scope {
            let worker = fork { produce(ch) }
            let r = ui.app.Runner.open<ui.app.Main, Msg>()
            let begun = std.sys.Clock.now()
            while r.next(
                mut state,
                { _, mut sh =>
                    sh.window(ui.app.MAIN, "Hades proof", 1100.0, 700.0)
                    sh.every("tick", std.time.millis(16), .Tick)
                },
                { _, s, mut v => draw(s, mut v) },
                { mut s, move _m, mut cmds =>
                    let now = std.sys.Clock.now()
                    if s.last_ns > 0 && now - s.last_ns > s.worst_ns { s.worst_ns = now - s.last_ns }
                    s.last_ns = now
                    s.ticks += 1
                    while ch.try_recv() is .Ok(text) { take_output(mut s, text) }
                    let _ = s.diff.scroll_by(40.0)
                    if now - begun > RUN_NS { cmds.quit() }
                },
            ) {}
            r.close()
            worker.cancel()
        }
        std.sync.Channel.release(move ch)
        try {
            std.sys.Stdio.write_out("ticks=${state.ticks} worst_gap_ms=${state.worst_ns / 1_000_000} bytes=${state.received}\n")?
        } catch { std.sys.IoError { .. } => return 1 }
        if state.received > 0 && state.worst_ns < 100_000_000 { 0 } else { 1 }
    }
}
````

- [ ] **Step 2: Build and run it**

```bash
blood build hades.proofs.stream_window.main -o /tmp/hades-stream-window
/tmp/hades-stream-window
echo "exit=$?"
```

Expected: a window with text arriving on the left and the diff moving on the right, then a line such as `ticks=490 worst_gap_ms=22 bytes=256953` and `exit=0`.

- [ ] **Step 3: Lint and commit**

Run: `blood lint pkg/proofs`
Expected: `ok: 0 lint findings`.

```bash
git add pkg/proofs
git commit -m "test: prove streaming output keeps the window responsive"
```

---

### Task 6: Record the results

**Files:**
- Modify: `docs/superpowers/specs/2026-12-23-hades-step-1-design.md` (section 13)

**Interfaces:**
- Consumes: the results of Tasks 2 to 5
- Produces: the decision to start plan 2, or to change the design

- [ ] **Step 1: Run everything once more, at the same time**

```bash
blood check
blood test pkg/core & blood test pkg/engine & blood lint pkg/core pkg/engine pkg/proofs & wait
```

Expected: `passed=12 failed=0`, `passed=13 failed=0` and `ok: 0 lint findings`.

- [ ] **Step 2: Add the results to the spec**

At the end of section 13, add a "Proof results" heading with one line per risk: what was run, the numbers it printed on this Mac, and whether it passed. Add the three known sandbox limits from Task 3. Record what was measured, not the example numbers in this plan.

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/specs/2026-12-23-hades-step-1-design.md
git commit -m "docs: record step 1 proof results"
```

- [ ] **Step 4: Stop and report**

If every proof passed, write plan 2. If one failed, stop and take the result back to the person, because the design has to change first.
