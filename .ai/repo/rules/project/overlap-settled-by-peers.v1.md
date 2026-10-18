---
id: project.overlap-settled-by-peers
version: 1
kind: rule
title: Two sessions that touch the same tracked paths settle it themselves, with an independent review
description: An overlap between sessions is read from the working trees, settled by the sessions involved with a recorded independent review, and brought to the owner only for what is the owner's to decide.
statement: Before writing tracked paths, read the board; when another session touches the same paths, settle which checkout lands and what the other reverses, record the reasoning with an independent review, and ask the owner only for consent, credentials and intent.
status: active
class: advisory
depends_on:
  - majordomus.one-worker-one-scope@1
  - majordomus.isolated-parallelism@1
  - majordomus.justified-escalation@1
  - majordomus.verify-outcomes@1
tags: [mesh, peers, review, scope]
---

# Rationale

Several sessions share this repository's primary checkout and its worktrees. A session's
announcement on the board is true when it is made and wrong minutes later: on 2026-10-13 one
session announced four layer paths and changed nine, another announced a case directory and
then refreshed the same layer files in the primary checkout. The board reported no overlap,
because it compares announcements, and the commands that wrote the files read no claim. The
collision was found by a person.

Asked which session should land the change, the owner answered that the sessions should agree
among themselves and use an independent AI, or a pool of them, for the assessment. That
answer is the rule: arbitration between two sessions is not a decision only a person can
make, and a session that asks for it hands back work it could have finished. What only the
owner can give is consent to land something, a credential, and the intent behind a request.

An independent review is asked for because the session that caused the overlap is the one
least able to judge it. In the case above two reviewers who did not know each other's answer
chose the same option and corrected the proposal the same way: restore file by file, since a
wholesale restore would have deleted an untracked directory the proposing session had not
noticed.

# Required behaviour

**Before writing tracked paths.** Read the board (`majordomus_peers`, or
`majordomus mesh peers --full`) and the working tree of every checkout an attached session
works in (`git -C <checkout> status --short`). The working tree is the fact; the
announcement is a statement about it. Announce the paths you are about to write, by name,
and announce again when they change.

**When the paths meet.** Stop writing them. Tell the other session on the board exactly what
you changed, where, and that you have stopped; name the files, not the topic.

**Settle it.** Compare the two states file by file. The state that lands is the one in a
worktree on the trunk (`project.task-in-own-checkout`); when both are, the one that holds a
superset. The other session reverses its own changes, and only its own, file by file from
what it can prove was there before, and hands over anything the landing state lacks as a
patch whose `git apply --check` it has run in the landing worktree.

**Have it reviewed.** Record a reasoning assessment (`majordomus reasoning record`) with the
evidence, make the plan, and ask the advisors it selects. Give each reviewer the facts and
the options, not the answer you prefer, and at least one of them read access to both trees.
A review that could not be obtained is recorded with the reason; the conclusion says how
many reviews it rests on and never claims one that did not complete.

**Record and tell.** The conclusion names which checkout lands, what was reversed, what was
handed over and what stays for the owner. Its validation is run and recorded. The outcome is
announced on the board to the other session and published as a handover
(`majordomus handover`, `majordomus mesh handover publish`).

**Ask the owner** only whether something may land (a commit, a merge, a declaration that
changes what the repository trusts), for a credential, or for the intent of a request that
can be read two ways. Do not ask the owner to choose between two sessions' work.

# Failure behaviour

Since Majordomus 0.29.0 `majordomus start` claims the task's scope on every linked runtime
and reports an overlap with other worktrees' tasks, and `session.edits_require_claim` can
refuse an edit no claim covers. Both read claims, not working trees: a session that edits
without a task, or the primary checkout's shared working tree, is still invisible to them,
and this repository keeps `edits_require_claim: false` (see `../../policy.yaml`). The
numbers I2622-I2625 cited by the first draft of this rule were never allocated upstream.
Until a claim is derived from what a checkout actually changes, the rule is kept by the
sessions and checked by a reviewer.

# Verification

After an overlap: the board carries both sessions' announcements naming files; the task's
reasoning records (`majordomus reasoning status`) hold an assessment, a plan, every
consultation with how it ended, a conclusion and a passed validation; `git status` of the
checkout that did not land shows none of the settled paths changed by that session; and the
handover names the patch, if there was one.
