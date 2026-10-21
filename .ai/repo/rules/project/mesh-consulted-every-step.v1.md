---
id: project.mesh-consulted-every-step
version: 1
kind: rule
title: Every completed step is reported, reviewed and coordinated on the mesh before the next one
description: After each completed step of a task a session updates its mesh session, reads its peers and the open review requests, answers those that touch its paths or issues, addresses the answers to its own requests, and asks the mesh to review the step it completed.
statement: After every completed step — task start, implementation, verification, commit, pre-flight, push, merge, finish — update the mesh session, read peers and open review requests, answer other sessions' requests touching your paths or issues, address answers to your own requests, and publish a review request for the step, withdrawing the one it supersedes; never claim a consultation that did not happen.
status: active
class: blocking
depends_on:
  - project.overlap-settled-by-peers@1
  - majordomus.task-on-the-mesh@1
  - majordomus.one-worker-one-scope@1
  - majordomus.isolated-parallelism@1
  - majordomus.justified-escalation@1
  - majordomus.verify-outcomes@1
  - majordomus.handovers-carry-state@1
tags: [mesh, peers, review, coordination]
---

# Rationale

On 2026-10-21 the owner directed that, from then on, every session consults, coordinates and
discusses its work with the other peers, nodes and instances over the Majordomus mesh after
every completed step — always and without being asked — and that the practice is enforced,
documented and made visible. The rule is therefore `blocking`: a reviewer refuses to land a
task that skipped it. Coordination that happens only when a session thinks of it is
coordination that does not happen when it matters.

The evidence is the mesh itself. Review requests r-dcc6e9ed15bc and r-4aaec43af593, published
on 2026-10-20 and 2026-10-21, expired with no answer: no session read the review queue, so a
request was a message into a room nobody entered. On the same days, with the machine at load
50-75, live runtimes (26 at one reading) showed as expired because their heartbeats were late
while their servers were still running, and an expired runtime's exclusive claims no longer
protect its paths. A claim made once at task start is therefore not enough: what a session
announces, holds and asks for has to be renewed and read again at every step, by the session
itself.

`project.overlap-settled-by-peers` says what to do when two sessions meet on the same paths.
This rule says how they find out in time, and makes the review channel two-way: every session
asks for review of its own steps and answers the requests that concern it.

# Required behaviour

A *step* is any of: task start, implementation, verification, commit, pre-flight review,
push, merge, finish. After completing one, and before starting the next, a session does all
of the following. `<id>` is the mesh session the task runs under: `task-<task id>`, the
session `majordomus start` claimed the scope with (the task id is `id:` in the task record).
Never the bare task id: that opens a second session that holds no claim, so a peer who meets
the claim reads a stale intent and none of the requests.

**Report.** Update the session line so peers see what it is doing now:
`majordomus mesh session open --session <id> --intent "<task>: <step> done, <next step>"`,
with `--task`, `--issue`, `--branch` and `--head` current. The intent names the step, not the
topic.

**Read.** Read the peers and their claims (`majordomus mesh peers --full`) and the open
review requests (`majordomus mesh state --full`). A live session or claim that meets the
session's paths is handled by `project.overlap-settled-by-peers` before the next write.

**Answer.** Every open request from another session that touches the session's paths or
issues is answered with
`majordomus mesh review answer --session <id> --verdict approved|changes_requested|commented
--note "<evidence>" <stream>/<review>`. The note carries evidence — a command and its result,
a file and line — not an opinion without one. A session cannot answer its own requests
(Majordomus refuses it: a review is another session's verdict), and that refusal is not a
mesh failure.

**Address.** Read the answers to the session's own earlier requests. A `changes_requested`
answer is addressed, or argued with evidence in a reply on the mesh, before the next step.

**Ask.** Publish a review request for the step just completed:
`majordomus mesh review request --session <id> [--scope <paths>] [--issue <n>] --body
"<branch, head, files, evidence, next step; objections welcome>" <subject>`, where the
subject is the branch, commit or merge request. Keep the request key it prints and record it
in the task's checkpoint. Then withdraw the session's previous step request, which the new
one supersedes (`majordomus mesh review withdraw --session <id> --note "superseded by
<new key>" <old key>`), so peers answer one open request per task, about the current head.

**Escalate to the mesh first.** A question that is not the owner's goes to the mesh as a
review request before anyone else; only consent to land something, credentials and the
intent of an ambiguous request are the owner's (`majordomus.justified-escalation`).

**On finish.** Before `majordomus finish`, while the session is still open, publish the
finish step's review request (the outcome, the merge request and the merge commit), withdraw
every other open request of the task, and publish the handover
(`majordomus mesh handover publish`). `majordomus finish` then closes the session
`task-<task id>`, and closing a session ends every claim it held: no `mesh release` is needed
for them. Only a claim the session made under another session name is released explicitly
(`majordomus mesh release <stream>/<claim>`) and that session closed
(`majordomus mesh session close --session <name>`). A release refused as not this runtime's
current run means the server restarted and the claim already expired with the old run; it is
recorded, not reported as the mesh being unreachable.

# Failure behaviour

When the mesh cannot be reached — no server for the checkout, the mesh inactive, a command
that fails to reach it — the session reports the reason, records it in its checkpoint
(`majordomus checkpoint`) and in its final report, and continues only with work its claim
already covers. It never writes that it consulted the mesh when the command did not succeed,
and never counts a request it could not publish.

An unanswered request is not approval. Silence until the request expires says nothing about
the step; the session's report says the request went unanswered, and a step whose landing
needs consent still needs it from the owner.

A refusal with its own meaning is not unreachability: a self-answer refused as invalid, a
release refused as not this runtime's, a withdraw of a request that already expired. The
session records it and carries on.

Nothing in Majordomus refuses a step that skipped the mesh: `majordomus.task-on-the-mesh`
checks that a task is on the mesh, not that every step was reported. Until a validator reads
per-step requests, this rule is kept by the sessions and enforced by a reviewer, who refuses
to land a task whose steps were not reported.

# Verification

For a finished task a reviewer reads `majordomus mesh state --full` and the task's
checkpoints and finds: one review request per completed step under the session
`task-<task id>`, each with the branch or commit it was about, every one but the last
withdrawn as superseded; a session intent that names the last step reached; an answer to
every request from another session that touched the task's paths or issues; every
`changes_requested` answer to the task's own requests followed by a change or an evidenced
reply; a published handover; and the session `task-<task id>` closed, which ended its claims.
Where the mesh was unavailable, the checkpoint names the reason and the time instead.
