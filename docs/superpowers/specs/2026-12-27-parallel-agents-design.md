# Agents side by side

Approved by the lead on 2026-12-27. Three parts, built in this order.

## Why

Hades had five agents and one of each job. Two tasks for the front end waited for the same agent, and
at most two tasks ran at once. The lead wants as many agents at work as the request needs, never the
same agent on two things, and no limits that Hades sets by itself.

## Part 1: an agent for every task

- When the teammate for a task is at work on another one, another agent with the same job joins. It has
  an ID with a number (`builder-2`), a name and, while there is one, a face of its own. It uses the
  model and the instructions of the teammate from Settings.
- The engine records this as `OwnerChanged`, so the log says who did the work. The rules in
  `core/stand_in.blood` allow it only while the work waits, for the same job, and never so that an
  agent checks a change it helped to write or gives both approvals.
- Whoever wrote the spec also plans. Whoever built a change takes it up again after a review, if free.
- Merges into one project still happen one after another. Everything else starts at once.
- No limits by default: tasks at once, tokens per task and tokens a day are empty, which is no limit.
  The person can set each one in Settings. What has begun is still never stopped by the limit for a day.
- Settings from 0.1.7 and earlier hold numbers Hades chose (2 tasks, 1,000,000 and 5,000,000 tokens).
  Exactly these become "no limit" once. Any other number was typed by a person and stays.
- One computer works on up to 32 tasks at a time, and up to 12 apps can run.

What stays: Stop, the pause after three failed reviews, the pause when a tool fails ten times in the
same way, and waiting when a provider says there are too many requests.

## Part 2: Hades decides how to split a request

- A person types what they want and does not have to choose between a task and a goal. The planner says
  whether it is one task or several parts, and which parts wait for others.
- With several parts the person sees the list and approves it, as with a goal today. One task goes on
  to its spec without another question.
- A person can still choose "one task" or "several parts" before they start.

## Part 3: helpers inside a task

- An agent can send up to four helpers at a time to look something up in the project. They read files
  and search. They cannot write, run commands or use the internet.
- Each gives a short report. The agent goes on when all reports are there.
- The session shows each helper below the agent that sent it, with what it was asked and what it used.
  Their tokens count for the task.
