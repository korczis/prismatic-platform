# Peer overlap

Another session touches the tracked paths you are about to write, or already wrote. The rule
is `project.overlap-settled-by-peers`; this is the sequence that keeps it. Every step reads
or writes a record that already exists in the layer, so nothing here is a new place to look.

```
majordomus mesh peers --full                  # who is attached, what each announced and claimed
majordomus mesh state --full                  # every live claim, including task scopes start made
git -C <each checkout> status --short         # what each one actually touches
   ... the paths meet: stop writing them ...
majordomus_announce (MCP) — claim: <name>     # to the other session: the files, the commands, "I have stopped"
diff / cmp, file by file                      # the two states; which is a superset; what each lacks
majordomus reasoning record  < assessment.json   # subject, facts, evidence, hypothesis, materiality
majordomus reasoning record  < plan.json         # the advisors the plan selects, and who it left out
   ... ask each selected advisor; record how each consultation ended ...
majordomus reasoning record  < conclusion.json   # who lands, what is reversed, what is handed over
   ... reverse your own changes file by file; write the patch; git apply --check it over there ...
majordomus reasoning record  < validation.json   # what was checked, the command, pass or fail
majordomus_announce (MCP) — the same claim    # the outcome, the patch path, what the other session owes
majordomus handover  < handover.md            # Objective, Current State, Next Action
majordomus mesh handover publish              # to every linked runtime
```

## The facts that make each step correct

- **The working tree outranks the announcement.** An announcement is informational and goes
  stale. Overlap is read from `git status` of the checkouts; the board tells you whom to
  tell.
- **Name files.** "The layer refresh" settles nothing; `.ai/repo/policy.yaml` does. A scope
  that names a directory overlaps with everything under it and helps nobody decide.
- **The landing state is the one on the trunk.** A change made in the shared primary
  checkout does not land from there (`project.task-in-own-checkout`); it is reversed there
  and carried to the worktree as a patch.
- **Reverse only what you can prove.** Restore a file from a copy you made before changing
  it, or from the command that regenerates it from the restored source; never restore a
  directory wholesale, and never from `git checkout` when the file held someone's
  uncommitted work before you touched it.
- **The brief is neutral.** A reviewer is given the facts, the file-by-file comparison and
  the options, including the one you do not favour. A reviewer that can read both trees
  finds what the brief got wrong; ask at least one that can.
- **A failed consultation is a record, not a silence.** Record it with its status and the
  reason. The conclusion counts the reviews that completed under its plans and cites any
  other opinion as a prior external opinion, which is what it is.
- **The owner is asked for three things:** whether something may land, a credential, and
  what a request meant. Which of two sessions' work survives is not one of them.

## What the tool does and does not do

`majordomus start` claims the task's scope on the mesh (advisory) and reports overlap with
other worktrees' tasks; `majordomus mesh state --full` shows every live claim. Neither sees a
session that writes without a task, nor what a working tree holds that no claim names, and
the commands that write the layer (`update`, `rules vendor update`, `init --extend`,
`recover`) consult no claim. Until they do, the first two steps above are the only thing that
finds an overlap before a person does.
