# Execution

The provider-neutral execution contract: what an executor of any kind receives for one issue, and
how it crosses the `Prismatic.AIBridge.Provider` boundary.

_Path: `apps/prismatic/lib/prismatic/milestones/execution`_

## Navigation

- **Parent**: [milestones/](../README.md)
- **Children**: (leaf directory) # RDME:NO_CHILDREN

## Modules

- `Prismatic.Milestones.Execution.Specification` — derived, JSON-ready specification for one issue
  (goal, context, scope, constraints, dependencies, acceptance criteria, validation, evidence,
  doctrine applicability, capabilities, autonomy, done condition, provenance); embeds into an
  AIBridge handoff request. Provider-specific data may only live under
  `extensions.provider_specific`, which the planning plane never reads.

## Invariants

- No provider, model or vendor-tool identity in the core contract; the fixture
  `test/fixtures/milestones/execution_specification.json` pins the shape and
  `test/prismatic/milestones/execution/specification_test.exs` proves the same request is accepted
  by two independent providers.
- A decision issue never becomes a handoff (`{:error, :human_required}`).
