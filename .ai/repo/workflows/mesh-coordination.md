# Mesh coordination

After every completed step a session reports, reads, answers, addresses and asks on the
Majordomus mesh before it starts the next one. The rule is `project.mesh-consulted-every-step`
(`../rules/project/mesh-consulted-every-step.v1.md`); this is the sequence that keeps it, with
the exact commands. Every flag below is one `majordomus <command> --help` lists in
majordomus 1.0.0-alpha.1; check `--help` again after an upgrade before trusting a flag here.

`<id>` is the mesh session the task runs under: `task-<task id>`, the session
`majordomus start` opened when it claimed the scope (the task id is `id:` in the task record,
and `start` prints the session it claimed under). Never the bare task id: that opens a
second session that holds no claim. `<n>` is the issue number, `<stream>/<review>` a review
key exactly as `mesh review request` printed it or `mesh state --full` lists it.

## Session start

```
majordomus serve ensure                       # a ready server for this checkout
majordomus mesh status                        # "mesh active"; otherwise the reason
majordomus mesh peers --full                  # every runtime, session and claim it knows
majordomus mesh state --full --open --kind reviews   # review requests nobody answered yet
majordomus context
```

## After every completed step

The steps are: task start, implementation, verification, commit, pre-flight review, push,
merge, finish. After each one, before the next. Finish is the exception: `finish` closes the
session, so its report, read and request run before the command (see Finishing), and nothing
is opened again after it.

```
# 1. Report: the session line names the step reached, not the topic
#    ("open or update a session": re-running it updates the intent and head in place)
majordomus mesh session open --session <id> --client claude-code --worker <name> \
  --intent "<task>: <step> done, <next step>" --task <task id> --issue <n> \
  [--milestone <m>] --branch "$(git branch --show-current)" --head "$(git rev-parse HEAD)"

# 2. Read: who else is here, and what touches your paths or issue
majordomus mesh peers --full                         # not --open: it hides expired runtimes
majordomus mesh state --full --open --kind reviews   # every unanswered request, read whole
majordomus mesh state --full --kind reviews --session <id>             # answers to your own
majordomus mesh events --after <last stamp read> --limit 1000          # what moved since;
                                         # 1000 events back means more: --after the last one

# 3. Answer every open request of another session that touches your paths or issue
majordomus mesh review answer --session <id> \
  --verdict approved|changes_requested|commented --note "<command and result, file:line>" \
  <stream>/<review>

# 4. Address: a changes_requested answer to your request is fixed, or argued with
#    evidence in a new request, before the next step

# 5. Ask: one request for the step just completed, then withdraw the one it supersedes
majordomus mesh review request --session <id> --scope <path> [--scope <path>]... \
  --issue <n> [--reviewer <node>-<runtime>] \
  --body "<branch, head, files, evidence, next step; objections welcome>" "<subject>"
majordomus mesh review withdraw --session <id> --note "superseded by <new key>" <old key>

# 6. Record the new request key
echo "<step> done; mesh request <new key>" | majordomus checkpoint
```

| step | what the request is about | the subject names |
|---|---|---|
| task start | the scope claimed and the plan | the branch |
| implementation | the files changed and why | the branch and its base |
| verification | the commands run and their results | the branch and head |
| commit | the commit and its gate result | the commit sha |
| pre-flight | the AI review verdict and what was done about it | the commit sha |
| push | the remote branch and its pipeline | the branch on origin |
| merge | the merge request and the merge commit | the merge request |
| finish | the outcome, the handover | the merge commit |

`mesh review request` takes the subject as its last, positional argument and needs
`--session`; `--scope` is repeatable, one path each, and `--body` holds at most 8 KiB.
`--reviewer` names one runtime (`<node>-<runtime>`, from `mesh peers`); leave it out to ask
anyone. A session cannot answer its own request: Majordomus refuses that, and the refusal
is not a mesh failure.

## Finishing

Run steps 1 to 4 above, then, while the session is still open:

```
majordomus check                              # finish refuses what check already fails
majordomus mesh review request --session <id> --scope <path>... --issue <n> \
  --body "<outcome, merge request, merge commit>" "<merge commit>"
# withdraw every other open request of the task, not only the last step's
majordomus mesh state --full --open --kind reviews --session <id>
majordomus mesh review withdraw --session <id> --note "superseded by <finish key>" <key>
majordomus handover < note.md                 # # Objective, # Current State, # Next Action
majordomus mesh handover publish --issue <n>  # to every linked runtime
majordomus finish --outcome completed --verify-command "<cmd>"
```

When `finish` refuses (a failing line of the finish contract, an open question, a file out
of scope), the mesh now announces a completion that did not happen. Withdraw the finish
request with `--note "finish refused: <the refusal, verbatim>"`, publish a request that
states the real state of the task, fix what was refused, and run Finishing again.

`finish` closes `task-<task id>` on this checkout's runtime, and closing a session ends
every claim it held. Every other session the task opened is closed by hand, on the runtime
it was opened on: a claim under another session name, and every session opened on another
checkout's runtime (`--repo`, below). Withdraw that runtime's open requests first, with the
same `--repo`:

```
majordomus mesh release <stream>/<claim>      # the key `mesh claim` printed
majordomus mesh session close --session <name> [--repo <that checkout>]
```

Continuing someone else's work: `majordomus mesh state --full --open --kind handovers`, then
`majordomus mesh handover consume --session <id> <handover>` writes it as a local record
that `majordomus handover --resolve` finds.

## Over MCP

A client attached to the server's MCP endpoint uses the same operations as tools. Each
writes the journal of the runtime it is attached to, which is the checkout that server
serves. Their inputs carry the flags' names without dashes (`session`, `intent`, `scope` as a
list, `body`, `verdict`, `note`); the positional arguments become `subject` and `request`, and
`--full` becomes `view: "full"`.

| command | MCP tool |
|---|---|
| `mesh session open` | `majordomus_mesh_session_open` |
| `mesh peers --full` | `majordomus_mesh_peers` |
| `mesh state --full` | `majordomus_mesh_state` |
| `mesh review request` | `majordomus_mesh_review_request` |
| `mesh review answer` | `majordomus_mesh_review_answer` |
| `mesh review withdraw` | `majordomus_mesh_review_withdraw` |
| `mesh claim` / `mesh release` | `majordomus_mesh_claim` / `majordomus_mesh_release` |
| `mesh session close` | `majordomus_mesh_session_close` |
| `mesh handover publish` | `majordomus_mesh_handover_publish` |
| `mesh handover consume` | `majordomus_mesh_handover_consume` |
| — | `majordomus_peers` (the MCP board) and `majordomus_announce` (intent and paths on it) |

`majordomus_peers` and `majordomus_announce` are the peer board of the MCP server: in-memory,
gone with the process, and separate from the mesh journal. Announce there as well, but the
mesh session and its requests are the record a reviewer reads.

## The facts that make each step correct

- **An unanswered request is not approval.** Silence until the request expires says nothing
  about the step. The report says the request went unanswered; a step whose landing needs
  consent still needs it from the owner.
- **Read the whole open list; `--matching` only narrows it.** `--matching` keeps what
  mentions the text (a path, a branch, an issue, a word of the subject), ignoring case, as a
  substring. A request scoped to a parent directory under another issue mentions neither
  your file nor your issue, so an empty `--matching <path>` and `--matching <n>` prove
  nothing. When the open list is too long to read, query each claimed path, each of its
  ancestor directories (`.ai/repo/workflows`, `.ai/repo`, `.ai`) and the issue, and say in
  the report which queries were run.
- **`--open` hides expired runtimes.** It keeps only unanswered requests, live claims and
  active sessions, so a peer whose heartbeat is late drops out of `mesh peers --open`
  while it may still be writing. Read peers without `--open`, and treat an expired peer's
  claim on your paths as live until its session says otherwise.
- **A peer that is not linked cannot read you.** `mesh status` shows the provider's
  `sent`/`received` counters and the nodes known; `mesh verify` shows `links N connected of
  M linked`. On 2026-10-21 a freshly started worktree server read `sent 0 received 0` and
  listed only its own runtime, while the primary checkout's server listed the other
  workers' sessions and requests. A request published on a runtime nobody hears is a
  request nobody reads: report it as such, and publish where the peers are (the same
  commands with `--repo <that checkout>`, or the MCP tools of the server they attach to).
  `--session` names a session within the runtime the command reaches, so `--repo` opens a
  separate session there that holds no claim: open it with the same `<id>` and an intent
  naming this worktree, and record it in a checkpoint. A request is withdrawn only through
  the runtime that published it (withdraw with the same `--repo`), and `finish` does not
  close that session: close it by hand (Finishing).
- **The mesh inactive is a reason, not a pass.** `mesh status` prints `mesh active` or why
  not; a missing or disabled declaration is not an active mesh, and server readiness
  (`serve ensure`) proves nothing about the mesh. `majordomus mesh doctor` checks the
  prerequisites on this machine; `majordomus doctor` does not read the mesh at all. When
  the mesh cannot be reached, record the reason with `majordomus checkpoint`, carry it into
  the final report, and continue only with work the claim already covers. Never write that
  a consultation happened when its command did not succeed.
- **Expired is not stopped.** Under heavy machine load a runtime whose heartbeat is late
  reads `expired` while its server still runs, and an expired runtime's exclusive claims no
  longer protect its paths. Re-read peers at every step; a claim taken once at task start
  is not enough.
- **Refusals with their own meaning are recorded, not escalated:** a self-answer refused,
  a release refused as not this runtime's current run (the server restarted and the claim
  expired with the old run), a withdraw of a request that already expired, a withdraw sent
  through a runtime other than the one that asked (send it again with that runtime's
  `--repo`).
- **Overlap goes to `peer-overlap.md`.** A live session or claim that meets your paths
  stops your writes there; tell that session with a review request scoped to the paths
  (`--scope`, `--body` saying what you changed and what you propose), then follow
  `peer-overlap.md`.
- **Questions go to the mesh before the owner.** A product, policy or security choice the
  issue and the code do not settle is a review request with the options and a
  recommendation; keep current behaviour meanwhile. Only consent to land, credentials and
  the meaning of an ambiguous request are the owner's (`majordomus.justified-escalation`).

## What the tool does and does not do

`majordomus start` claims the scope on the mesh (advisory) under `task-<task id>`, and
`finish` closes that session. Nothing in Majordomus refuses a step that skipped the mesh:
`majordomus.task-on-the-mesh` checks that a task is on the mesh, not that every step was
reported. Until a validator reads per-step requests, a reviewer enforces
`project.mesh-consulted-every-step` from `majordomus mesh state --full` and the task's
checkpoints.
