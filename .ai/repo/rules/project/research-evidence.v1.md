---
id: project.research-evidence
version: 1
kind: rule
title: Research deliverables carry typed, linked, cross-checked claims
description: A research report or due-diligence deliverable states for every claim how it is known, links it to its source, and says whether a second independent source agrees.
statement: In a research deliverable, type every claim, link it to the document it rests on, check each key claim against a second independent source, and never present a failed lookup as an empty result.
status: active
class: blocking
depends_on:
  - majordomus.verify-outcomes@1
tags: [research, evidence, osint, due-diligence]
---

# Rationale

A research deliverable is read by someone who was not there when the sources were read and
who will act on it. A number without a source cannot be checked, a claim resting on one
reading cannot be told from one confirmed twice, and "nothing found" written after a request
that failed is a false clean result. All three happened in one competitor-research case in
October 2026: a contract was reported as missing from the public register because the search
used an identifier the register does not carry; a memorandum of interest was reported as a
firm sale on the strength of one press article; and a conclusion that no permit application
had been filed rested on a notice board that by law does not announce such applications.
Each was caught only when a later pass re-read the primary document.

# Required behaviour

Every claim in a research deliverable carries one of five types, visible to the reader:
verified (read at the source by the author), derived (computed or inferred from verified
inputs, with the step shown), estimate (a judgement, with its basis), missing (searched for
and not found, naming where) and unknown (the source could not be read).

A request that failed, timed out or was blocked is unknown, never missing and never clean.
A search that returned nothing counts as missing only when a positive control on the same
source returned something.

Every claim links to the document it rests on: the public original, and a saved copy with
its retrieval date. A press article is a secondary source and is labelled as one; where the
issuer's own document exists, it is the source.

Each key claim — one a conclusion or a recommendation depends on — is checked against a
second independent source, and the deliverable says which claims are confirmed twice, which
rest on one source, and which sources contradict each other. Open contradictions are listed,
not resolved by choosing the convenient reading.

When a delegated worker returns findings, the author re-reads the primary document behind
each headline finding before repeating it.

A correction is stated where the wrong claim stood, with what was wrong and why, and the
earlier version is not silently replaced.

A document bought from a metered source is stored in a durable cache before it is parsed
and looked up there before anything is bought again. Extracts that contain personal
identifiers of natural persons stay out of deliverables; a summary without them is published
instead.

Sale prices, asking prices and achieved prices, and likewise rents, are kept apart and never
added together.

# Failure behaviour

Nothing in the tool decides this rule, so a violation is found by a reviewer or by the
reader. A deliverable with an untyped or unlinked key claim, or with a failed lookup reported
as an empty result, is not complete, and a completion claim for it is false.

# Verification

A reviewer opens the deliverable and checks, for a sample of key claims, that the type is
shown, the link opens the cited document, and the claims register (or its equivalent) records
the second source or the absence of one. For a negative finding the reviewer asks for the
positive control.
