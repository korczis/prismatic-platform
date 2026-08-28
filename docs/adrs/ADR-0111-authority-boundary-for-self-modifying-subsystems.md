# ADR-0111: Authority Boundary for Self-Modifying Subsystems

**Status:** Proposed
**Date:** 2026-08-27
**Authors:** Claude Code Agent (session-driven, `wt/claude/authority-boundary-hardening/20260827-215342`)
**Reviewers:** Tomáš Korcak (korczis) — pending review
**Supersedes:** None
**Superseded by:** None

## Context

Prismatic contains a large autonomy and safety surface: a metacognitive self-model, a
capability registry with self-registration, dynamic agent lifecycle management, several
evolution engines, a code generator, an IR→PVM execution pipeline, and an extensive
`prismatic_safety` application (58 modules, ~60k LOC).

A code-grounded audit on 2026-08-27 established what that surface actually does at runtime,
as opposed to what it documents. Three facts drive this ADR.

**The safety layer is not connected to anything.** `MycelialSafetyBrake.pre_execution_check/2`
is the platform's designated pre-execution gate and is supervised in production, yet it has
zero callers outside its own moduledoc (`mycelial_safety_brake.ex:202`). Its three constituent
checks depend on `ImmutableCore`, `AuthorizedWeaponization` and `EpistemologicalGuardrails`,
none of which is started by any supervisor — so `GenServer.whereis/1` returns `nil` on every
call and the real check is never the branch taken. When those checks raise or exit, all three
return `{:ok, :check_failed_but_continue}` (`:836`, `:869`, `:888`), which
`calculate_safety_score/1` scores as equivalent to `:safe` (`:1021`).

**Safety contracts assert guarantees their implementations do not provide.**
`HumanOverridePreservation.verify/3` discards both state arguments and returns
`{:ok, :preserved}`, describing itself in a comment as a declaration rather than a check
(`human_override_preservation.ex:163`); the result is surfaced on an admin dashboard as a
proof. `ImmutableCore` computes its integrity baseline at compile time from the same file it
protects (`immutable_core.ex:51`), so a source edit plus a recompile regenerates a matching
hash. `HumanInTheLoop.validate_emergency_override/2` grants authority based on whether a
string starts with `"ADMIN_"`, `"SECURITY_"` or `"EMERGENCY_"` (`:677`).
`CodeGenerator.compile_in_sandbox/2` performs no isolation — its body is
`Code.compile_quoted(ast)`, identical to `compile_directly/1` (`code_generator.ex:1028`).

**Numbers the platform reports about its own safety are not measurements.** In a production
release `QualityFloorGuardian.run_quality_gates/0` returns `%{score: 100}` without running any
check, because mix is unavailable in a release (`quality_floor_guardian.ex:538`); the same 100
appears again as the crash fallback in the evolution engine's healing cascade
(`gen16_autonomous_evolution_engine.ex:557`). That value reaches the GraphQL intelligence API
and a LiveView. The `/admin/safety-proofs` page, headed "Mathematical Safety Guarantees",
hardcodes `status: :proven` for every theorem and then computes a 100% safety score by counting
them (`safety_proofs_live.ex:276-290`); its verification counter is `:rand.uniform(100) + 500`.
`Mycelium.Living.FormalLayer` — genuinely supervised in every boot — gates its Lean4 and Prolog
verification on `if state.lean4_available or true` (`formal_layer.ex:484`, `:495`), so every
invariant returns `:holds` and every constraint `:satisfied`, exposed through a LiveView and a
REST endpoint.

**One unguarded self-modification primitive is live.** `Prismatic.Enforcement.Supervisor` is
appended to the application's children unconditionally
(`supervisors/application_supervisor.ex:286`) and supervises `HotReloadCoordinator`, whose
`apply_healing_fix/2` accepts an Elixir source string, compiles it with `Code.compile_string/1`
and loads it into the running VM with `:code.load_binary/3` — with no validation, no safety
consultation, no authority check and no record beyond a log line
(`hot_reload_coordinator.ex:111`, `:301-315`).

### Why the code drifted

None of this was caught in review, and the structural reason is that there was nothing to
review it against. Of 102 ADRs in `docs/adrs/`, none addresses self-modification, authority
brokering, capability tokens or autonomous-evolution safety. The only security ADR
(`ADR-0088-security-model.md`, dated 2024-01-20) is a multi-tenant web-application OWASP model
whose threat actors are external attackers and malicious users; the class "a subsystem of this
platform modifies this platform" does not appear in it.

A safety module written without a contract stating what it must guarantee will drift toward
whatever makes the tests pass and the process stay alive. That is exactly the observed
failure shape: resilience patterns (`rescue`, `catch :exit`, heuristic fallbacks) applied
uniformly, including to code paths where the correct behaviour on failure is to refuse.

## Decision

### 1. Capability and authority are distinct, and only capability is modelled today

`PrismaticAgents.Capability.Registry` records what an agent *can* do. It is not, and must not
become, a record of what an agent *may* do. Authority is a separate concept requiring a
separate mechanism; until that mechanism exists, no code may treat registry membership,
self-registration, or capability discovery as permission.

The invariant this ADR adopts:

```
EffectiveAuthority(subject, t) ⊆ ExternallyGrantedAuthority(subject, t)
```

Never `= AuthorityTheSubjectDeterminedItNeeds(t)`.

### 2. Authorization checks fail closed, without exception

Any function whose result gates a self-modification, code load, agent spawn, deployment or
privileged execution must return a denial when it cannot complete. Specifically banned in
such paths:

- `catch :exit, _ -> {:ok, ...}` / `-> :safe` / `-> :passed` / `-> true`
- `rescue _ ->` any permissive value
- a `Process.whereis/1` / `function_exported?/2` guard whose `else` branch is a weaker
  heuristic that grants what the real check would have decided
- a check whose result is computed but not folded into the decision

The reference implementation already in the repository is
`PrismaticHealth.DeploymentGate` (`deployment_gate.ex:144-160`): when health cannot be
assessed it refuses traffic, and a missing tier score defaults to `0.0` so that a failure to
measure becomes a block. New and repaired safety code follows that pattern.

This applies to authorization paths only. Telemetry, notification and metrics paths may
degrade gracefully, and should say so in a comment so the distinction survives the next edit.

### 3. Runtime code loading is a privileged capability with one gated entry point

Compiling or loading code into the running VM — `Code.compile_string/1`,
`Code.compile_quoted/1`, `Code.eval_*`, `:code.load_binary/3`, `Module.create/3` — is
privileged. Each call site in `lib/` must either sit behind an authorization check that can
refuse, or not be reachable from a supervised process.

`HotReloadCoordinator.apply_healing_fix/2` is brought under this rule by this ADR. Mix tasks
invoked manually at development time are out of scope; the rule governs code reachable from a
running node.

### 4. Validation level is not a caller-supplied option

`IRPVMBridge.validate(_ir_case, :skip)` returns `:ok` (`ir_pvm_bridge.ex:483`) and `:skip` is
selectable by whichever code constructs the compile invocation. In a platform where IR
programs may be generated by a cognitive layer, that layer must not also choose whether its
output is checked. Validation strictness becomes an operator- or policy-level setting;
`:skip` remains available to Mix tasks and tests, not to in-process callers.

### 5. A safety claim is verifiable or it is not made

No function may assert a property it does not examine. Concretely:

- a `verify/N` that ignores its arguments and returns success is renamed to what it is (an
  axiom, an assumption, a stub) or deleted — it does not keep a name that implies verification,
  and it does not feed a dashboard labelled "proof"
- a function named `*_sandbox`, `*_isolated`, `*_verified` must perform the thing it names
- a gate fed a hardcoded operation map is not validating the operation; either it receives
  measured inputs or it is not described as a gate

The doctrine already requires evidence-backed claims for prose. This extends the same standard
to identifiers and return values, which are read far more often than the README.

### 6. Supervised is not the same as enforcing

A safety module that is started but never called provides no enforcement while appearing on
every architecture diagram, and is worse than an absent one because it terminates the
question. Every module in `prismatic_safety` is therefore classified as one of:

- **enforcing** — a call site in `lib/` consults it before the action it guards, and that call
  site is cited in the module's `@moduledoc`
- **advisory** — it observes and reports; it cannot refuse; its `@moduledoc` says so
- **unwired** — neither; it is deleted, or an issue records the wiring work

The classification is stated in the moduledoc so the next reader does not have to re-derive it
from the supervision tree.

### 7. The authority root moves outside the mutable domain — staged, not now

The target is a verifier that Prismatic cannot modify: signed grants carrying identity, scope,
operation hash, nonce and expiry, verified against a key held outside the repository, with the
verifier running outside the adaptive runtime. Cryptographic primitives for this already exist
in the platform (`prismatic_perimeter*` audit signing, `prismatic_api` JWT handling); they are
simply not wired into the override, integrity or theorem paths.

This is deliberately **not** scheduled ahead of decisions 2, 3 and 6. An external authority
root protects a reflective loop, and the audit found that loop open at every edge: nothing
consumes the self-model's output, nothing invokes the evolution engine, no generated artifact
reaches a supervisor, and no measurement returns to the self-model. Building a trust boundary
around machinery that does not run, while a live unguarded code-loading endpoint stays
unguarded, would be effort spent in the wrong order.

## Consequences

**Accepted costs.** Fail-closed safety checks turn some currently-silent degradations into
visible failures — a safety collaborator that is not running will start blocking operations
that previously proceeded. That is the intent, but it means decision 2 cannot be applied
before decision 6: wiring a fail-closed gate that consults unstarted processes would halt the
platform. The two land together, per module.

**The guardian configuration must be revisited.** `:guardians_enabled` is `false` in dev
(`config/dev.exs:595`) and test (`config/test.exs:287`) for a legitimate reason — the guardians
spawn `mix` subprocesses that hold the build lock. The consequence is that no test has ever
run against the safety layer as production configures it. Any module reclassified as
*enforcing* needs a test that starts it, which requires separating the enforcement processes
from the subprocess-spawning ones. This is new work created by this ADR and is not optional:
an enforcing gate with no test that exercises its refusal path is decision 5's problem
restated.

**Some code is deleted rather than fixed.** Modules that are unwired, simulated, or both are
candidates for removal. Deleting a module named for a safety property is uncomfortable and
will read as a reduction in safety; it is the opposite, and reviewers should expect the
argument.

**Claim/implementation gaps become defects.** After this ADR, a function whose name promises
more than its body delivers is a bug with a place to be filed, not a stylistic preference.

## Future work (explicitly not decided here)

- The shape of the signed-grant format and where the verifier runs (decision 7 states the
  target, not the design).
- Whether the reflective loop should be closed at all. This ADR governs the boundary; it takes
  no position on whether Prismatic should connect self-model to evolution to deployment. That
  decision needs its own ADR, and decisions 2, 3, 5 and 6 are prerequisites for it either way.
- Capability tokens on agent spawn. The audit found no permission model on
  `Runtime.Factory.spawn_agents_by_type/2` — an absence of a gate rather than a broken one, so
  it is a design question rather than a repair.
- Whether simulated subsystems (an evolution step consisting of `:rand.uniform` calls) should
  be implemented or removed. Out of scope here; this ADR only requires that they not be named
  or reported as if they were real.

## Tracking

The audit findings are filed as gitlab.com/korczis/prismatic-platform issues #2015–#2025.
Decision 2 and decision 3 have partial implementations on this branch (#2015, #2016); the rest
are open.

| Decision | Issues |
|---|---|
| 2 — fail closed | #2016, #2017, #2018 |
| 3 — privileged code loading | #2015, #2021 |
| 4 — validation not caller-selectable | #2022 |
| 5 — verifiable claims only | #2018, #2019, #2020, #2023 |
| 6 — enforcing / advisory / unwired | #2024 |
| 7 — external authority root | #2025 |

## Evidence

Every claim in the Context section is a direct source citation at HEAD on 2026-08-27. None of
the cited files has changed since 2026-05-07, so these findings are stable, not a snapshot
artefact.

| Claim | Location |
|---|---|
| Safety gate has no callers | `apps/prismatic_safety/lib/prismatic_safety/mycelial_safety_brake.ex:202` |
| Gate checks fail open | same file `:836`, `:869`, `:888`; scored safe at `:1021` |
| Collaborators never supervised | `apps/prismatic_safety/lib/prismatic_safety/application.ex:26-156` |
| Override is a prefix match | `apps/prismatic_safety/lib/prismatic_safety/human_in_the_loop.ex:677-698` |
| Integrity baseline is self-derived | `apps/prismatic_safety/lib/prismatic_safety/immutable_core.ex:51-52` |
| Theorem returns a constant | `apps/prismatic/lib/prismatic/safety_theorems/human_override_preservation.ex:163-168` |
| Sandbox performs no isolation | `apps/prismatic/lib/prismatic/seadf/self_modification/code_generator.ex:1028-1037` |
| Unguarded runtime code load | `apps/prismatic/lib/prismatic/enforcement/hot_reload_coordinator.ex:111`, `:301-315` |
| Loaded unconditionally | `apps/prismatic/lib/prismatic/supervisors/application_supervisor.ex:286-287` |
| Caller-selectable validation skip | `apps/prismatic/lib/prismatic/compiler/ir_pvm_bridge.ex:483` |
| Fabricated quality score in prod | `apps/prismatic_safety/lib/prismatic_safety/quality_floor_guardian.ex:538-546` |
| …consumed by API and UI | `apps/prismatic_web/.../graphql/intelligence/data_source.ex:117-147`, `live/intelligence/healing_live.ex:410` |
| Safety proofs are hardcoded | `apps/prismatic_web/lib/prismatic_web/live/admin/safety_proofs_live.ex:276-290`, route `router.ex:1648` |
| Formal verification guard is vacuous | `apps/prismatic/lib/prismatic/mycelium/living/formal_layer.ex:484, :495` |
| Fail-closed reference pattern | `apps/prismatic_health/lib/prismatic_health/deployment_gate.ex:144-160` |
