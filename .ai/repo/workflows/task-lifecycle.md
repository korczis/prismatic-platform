# The task lifecycle

One active task per checkout. A task claims the paths it may touch and the profile it runs
under; everything else is derived from Git and from what the task records.

Every session first ensures the shared server and checks the mesh, including clients
that do not emit the session-start hook. These commands are safe to repeat; do not wait
for the user to ask for startup. `session.ensure_server_on_start: true` remains the
automatic hook path. If a sandbox blocks process or socket access, retry with the
required execution permission and report the actual result. If the server is ready but
the mesh is inactive, report its reason; a missing or disabled declaration is not an
active mesh. Never claim mesh health from server readiness alone.

```
majordomus serve ensure        # ensure a ready server for this checkout
majordomus mesh status         # verify mesh activation; report why if inactive
majordomus context             # orient before starting or resuming work
majordomus start "<task>" --scope <paths> [--profile <name>]
# then report, read, answer and ask on the mesh: mesh-coordination.md
majordomus context            # refresh after claiming the task
   ... work ...
majordomus checkpoint         # progress, on stdin, at the profile's interval
majordomus check              # before claiming anything is done
# after every completed step: mesh-coordination.md, under task-<task id>
majordomus handover < note.md # to continue in another session, or
# before finish: the finish-step request and mesh handover publish (mesh-coordination.md)
majordomus finish --outcome <completed|partial|blocked|no_match|failed> --verify-command "<cmd>"
```

`start` refuses while a task is active here: hand it over or finish it first. `check`
and `finish` fail on a touched file outside the claimed scope. `finish --outcome
completed` evaluates every line of the finish contract the policy selects and writes
nothing when any line fails; the other outcomes are honest statements that the work did
not complete, and each needs a note saying what comes next (`# Next Action`) or why
(`# Reason`). `no_match` means the thing sought does not exist; `failed` means the work
could not be done. They are different facts.

Every completed step, from task start to finish, is reported on the mesh, its peers and
open review requests read, requests touching the task's paths or issue answered, answers
to its own requests addressed, and a review of the step requested, under the session
`task-<task id>` that `start` opened (`project.mesh-consulted-every-step`). The commands
and the facts behind them are in [`mesh-coordination.md`](mesh-coordination.md). An
unanswered request is not approval, and a mesh that cannot be reached is recorded with its
reason, never reported as consulted.

Never author identity fields. `repository_id`, `branch`, `head`, `working_tree` and
`changed_files` on any record are computed from Git; a body that carries them is refused.

Escalate capability and effort only when the profile allows it and record that you did.
Think as hard as the task needs and report as briefly as the profile says: execution
depth is not output verbosity.
