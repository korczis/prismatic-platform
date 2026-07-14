# AIAD Command Specification: doctrine-mission

<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 6
  max_agents: 12
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION**:

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` are launched when `Task`/`Agent` is available.

**Selection algorithm** (per `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between `min_agents` and `max_agents` top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

<!-- ORCHESTRATION_FANOUT:END -->

```yaml
command-spec:
  id: "doctrine-mission"
  name: "Full-Repository Doctrine Enforcement Mission"
  version: "1.0.0"
  created: "2026-07-13"
  category: "quality_enforcement"
  classification: "FULL_REPOSITORY_DOCTRINE_ENFORCEMENT_EXHAUSTIVE"
  authority_level: "COORDINATOR"
  status: "ACTIVE"

  aliases:
    - "full-doctrine"
    - "doctrine-enforce"
    - "doctrine-full-mission"

  agent: "doctrine-enforcement-orchestrator"
  domain: "quality_enforcement"
  scope: "repository_wide"

  priority: "P1"
  complexity: "EXPERT"
  estimated_duration: "2-12h (task-dependent; exhaustive, repository-wide, not a fast command)"

  output_types:
    - "mission_result"
    - "doctrine_compliance_table"
    - "type_safety_report"
    - "test_evidence"
    - "documentation_evidence"
    - "security_performance_report"
    - "completion_declaration"

  dependencies:
    mix_tasks:
      - "compile"
      - "test"
      - "credo"
      - "dialyzer"
      - "check.doctrines"
      - "format"
      - "docs"
    policies:
      - "3NL"
      - "NMND"
      - "NWB"
      - "FLLM"
      - "M5M"
      - "NCLB"
      - "TACH"
      - "ZERO"
      - "PERF"
      - "SEAL"
      - "DEPS"
      - "DOCS"
      - "OTEL"
      - "GITL"
      - "KNOW"
      - "RDME"
      - "NLLB"
      - "HYGIENE"
      - "CZE"
      - "BURL"
      - "CDUP"
      - "TEAM"
      - "SCTX"
```

## Synopsis

Loads the full-repository doctrine enforcement mission prompt template and executes it against a user-supplied task: complete, evidence-based, doctrine-compliant implementation, typing, testing, documentation, and repository-consistency work across the entire affected surface — not a plan, not a review, not a superficial cleanup.

## Description

The `/doctrine-mission` command loads
`.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` in full, substitutes the
user's task description (and any supplied requirements, out-of-scope items, and constraints)
into **Section 19 (TASK-SPECIFIC INPUT)** of that template, and dispatches the resulting
prompt for execution by the strongest available Claude Code model.

The underlying prompt template is a standalone mission specification (not part of the
route-align template family registered in `PROMPT_REGISTRY.md`). It instructs the executing
agent to act as the principal implementation, verification, architecture, documentation, and
repository-consistency agent for the Prismatic Platform, and to:

- locate and read the canonical, repository-authoritative definition of every applicable
  doctrine pillar before making changes — never infer pillar meaning from its acronym
  (prompt Section 1);
- follow non-negotiable operating principles: evidence before claims, no fake abstractions,
  no bypasses, and re-evaluation of scope after every implementation step
  (prompt Section 2);
- perform required initial discovery of repository state, platform context, and an impact
  map before any implementation begins (prompt Section 3);
- enforce M5M across the full lifecycle of the task, not merely the final code
  (prompt Section 4);
- apply mandatory typing across Elixir, JavaScript/TypeScript, and serialized/configuration
  formats for every changed boundary (prompt Section 5);
- meet implementation requirements covering root-cause correction, real production behavior,
  OTP/supervision correctness, an explicit error model, security review of every changed trust
  boundary, measured performance, and observability (prompt Section 6);
- meet testing requirements across all applicable testing layers, regression tests, positive
  and negative coverage, concurrency/determinism, coverage evidence, and full-suite validation
  (prompt Section 7);
- meet documentation requirements including a documentation impact scan, ExDoc regeneration,
  future-state documentation, verified examples, and machine-readable documentation/registry
  synchronization (prompt Section 8);
- enforce documentation requirements automatically rather than merely requesting them in prose
  (prompt Section 9);
- address UI/LiveView, deployment/release, dependency hygiene, and duplication-prevention
  requirements where applicable (prompt Sections 10–13);
- execute through the seven-stage stepwise execution protocol: Stage 0 Baseline, Stage 1
  Contract definition, Stage 2 Smallest complete vertical slice, Stage 3 Expand to complete
  affected scope, Stage 4 Repository consistency, Stage 5 Hardening, Stage 6 Final validation
  (prompt Section 14);
- satisfy the required acceptance criteria across architecture, M5M, types, testing,
  documentation, security, performance, observability, and repository hygiene before declaring
  completion (prompt Section 15);
- perform a final review protocol over the full diff before reporting (prompt Section 16);
- produce the required final output in the exact structured format defined in prompt
  Section 17 (mission result status, implemented changes, doctrine compliance table, type
  safety report, test evidence, documentation evidence, security/performance report, remaining
  issues, final repository state, completion declaration);
- avoid the prohibited completion language listed in prompt Section 18 (e.g. "should work",
  "production-ready", "complete", "robust") unless backed by direct validation.

**This command does not invent new mission behavior.** It is a thin, faithful dispatch layer:
it fills Section 19 of the prompt template with the task-specific input supplied by the
operator and starts execution per the template's own Section 20 START COMMAND. All mission
substance — scope, rigor, required evidence, and completion semantics — is defined by the
prompt template itself.

**Core Capabilities:**
- Deterministic loading of the canonical mission prompt from
  `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md`
- Structured substitution of task, requirements, out-of-scope items, and constraints into
  Section 19
- `--dry-run` mode to inspect the fully-substituted prompt before committing to execution
- Full execution of the mission's seven-stage stepwise protocol with re-evaluation after every
  step
- Enforcement of the mission's own evidence vocabulary (VERIFIED / PARTIALLY VERIFIED /
  NOT VERIFIED / BLOCKED / NOT APPLICABLE) and structured Section 17 final output

## Syntax

```bash
/doctrine-mission <task description> [OPTIONS]

# Examples:
/doctrine-mission "Harden the OSINT sources_loader Meilisearch discovery path" --constraints "no schema changes to sources.yaml"
/doctrine-mission "Bring apps/prismatic_core/git_trees.ex to full doctrine compliance" --out-of-scope "unrelated GitTrees CLI flags"
/doctrine-mission "Implement missing @spec coverage across apps/prismatic/lib/prismatic/osint" --dry-run
```

## Arguments

### Required
- `<task description>` — the actual implementation task to run through the mission
  (substituted into prompt Section 19, "Apply this protocol to the following task")

### Optional Flags
- `--requirements <text>` — required features, bugs, files, routes, contracts, or acceptance
  criteria (substituted into prompt Section 19, "Task-specific requirements"; default: derived
  from `<task description>` if omitted)
- `--out-of-scope <text>` — true out-of-scope items (substituted into prompt Section 19,
  "Explicitly out of scope"; default: `"NONE"` if omitted, matching the template's own default)
- `--constraints <text>` — deployment, compatibility, data, security, or deadline constraints
  (substituted into prompt Section 19, "Known constraints"; default: `"NONE"` if omitted)
- `--dry-run` — render the fully-substituted mission prompt (all 20 sections with Section 19
  filled in) and stop; do not dispatch it for execution
- `--scope <path>` — restrict the initial impact map to a named app/module as a starting point
  (the mission's own Section 3.4 impact-map discovery still applies in full; this only seeds
  discovery, it does not bound the final affected surface)

## Workflow Phases

The workflow phases below map directly onto the mission prompt's own Section 14 "Stepwise
Execution Protocol" and the surrounding sections that stage requires. This command does not
add phases beyond what the prompt template already defines.

### Phase 0: Prompt Assembly
1. Read `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` in full
2. Substitute `<task description>` into Section 19 "Apply this protocol to the following task"
3. Substitute `--requirements`, `--out-of-scope`, `--constraints` into the corresponding
   Section 19 blocks (defaulting out-of-scope/constraints to `"NONE"` where not supplied)
4. If `--dry-run` was passed, output the fully-assembled prompt and stop here

### Phase 1 — Stage 0: Baseline (prompt Sections 3, 14)
1. Load all governing repository instructions per prompt Section 1 (CLAUDE.md, AGENTS.md,
   `.aiad/policies/**`, `.claude/modules/reference/protocols/**`, registries, hooks, CI)
2. Capture git state: `git status --short`, `git branch --show-current`, `git rev-parse HEAD`,
   `git log -1 --oneline`
3. Identify the canonical definition of every applicable doctrine pillar — do not infer meaning
   from acronyms
4. Run initial fast gates and record pre-existing failures
5. Deliverable: baseline record, doctrine map, impact map, initial risk register

### Phase 2 — Stage 1: Contract Definition (prompt Section 14)
1. Define intended behavior, invariants, types, error model, and acceptance criteria before any
   broad implementation
2. Deliverable: verified implementation contract, test matrix, documentation matrix

### Phase 3 — Stage 2: Smallest Complete Vertical Slice (prompt Section 14)
1. Implement the smallest end-to-end slice that uses real backend behavior, is typed, is
   tested, is documented, is observable, and passes focused doctrine checks
2. Do not build multiple incomplete layers in parallel — one complete wedge first

### Phase 4 — Stage 3: Expand to Complete Affected Scope (prompt Section 14)
1. Incrementally cover remaining callers, failure paths, runtime integration, UI, persistence,
   deployment, and documentation
2. After each increment, repeat the full DISCOVER → DEFINE → IMPLEMENT → FORMAT → COMPILE →
   TEST → STATIC ANALYZE → DOCTRINE CHECK → DOCUMENT → REVIEW DIFF → RE-EVALUATE SCOPE loop
   (prompt Section 2.4)

### Phase 5 — Stage 4: Repository Consistency (prompt Section 14)
1. Perform repository-wide reference scanning for changed module names, functions, routes,
   events, configuration, commands, and defaults (prompt Section 8.1)
2. Update docs, examples, registries, policies, commands, CI, runbooks, diagrams, generated
   indexes, and session context; remove obsolete references

### Phase 6 — Stage 5: Hardening (prompt Section 14)
1. Run negative tests, concurrency tests, security review (prompt Section 6.5), performance
   review (prompt Section 6.6), and observability review (prompt Section 6.7)
2. Run documentation generation and clean-environment checks; fix all discovered issues

### Phase 7 — Stage 6: Final Validation (prompt Sections 7.6, 14, 16)
1. Run all applicable quality gates in repository-prescribed order (at minimum: formatting,
   compilation with warnings as errors, focused tests, affected-app tests, umbrella tests,
   coverage, Credo strict, Dialyzer, doctrine checks, security checks, dependency checks,
   documentation build, generated-file consistency, and Playwright/E2E or
   release/deployment validation where affected)
2. Perform the final review protocol: inspect `git status --short`, `git diff --stat`,
   `git diff --check`, and the full `git diff`; account for every changed file
3. No completion status may be issued until all blocking gates pass

### Phase 8: Structured Reporting (prompt Section 17)
1. Produce the mission's required final output exactly as specified — mission result status,
   implemented changes, doctrine compliance table, type safety report, test evidence,
   documentation evidence, security/performance report, remaining issues, final repository
   state, and completion declaration
2. Do not use prohibited completion language (prompt Section 18) without direct validation
   backing every claim

## Quality Gates

These are the mission template's own acceptance criteria (prompt Section 15) — this command
does not define separate or additional gates. The task is complete only when every applicable
criterion below is VERIFIED:

- **Architecture** — implementation matches repository architecture; no duplicate subsystem
  introduced; ownership and boundaries explicit; public contracts stable and documented;
  runtime lifecycle supervised; failure behavior explicit
- **M5M** — canonical requirements located; applicability mapped; contracts implemented,
  typed, tested, documented; validation passes
- **Types** — all changed public Elixir functions have accurate `@spec`; public domain types
  documented; serialized contracts have schemas/validators; no unjustified broad
  `term()`/`map()`/`any`; Dialyzer passes without newly hidden warnings
- **Testing** — regression tests exist for bug fixes; positive and negative paths covered;
  concurrency behavior verified where relevant; integration paths real; E2E coverage exists
  where user workflows changed; coverage gates pass; no test disabled to pass
- **Documentation** — ExDoc updated; READMEs updated; CLAUDE.md/AGENTS.md guidance updated
  where affected; architecture/operational/deployment docs updated; examples verified;
  registries and machine-readable docs synchronized; documentation validation passes
- **Security** — trust boundaries reviewed; inputs validated; secrets protected; authorization
  enforced; negative security tests exist where appropriate; security scanners pass
- **Performance** — hot paths assessed; benchmarks exist where performance claims are made; no
  obvious unbounded behavior introduced; performance gates pass
- **Observability** — important operations emit useful telemetry; failures observable;
  sensitive values not logged; telemetry contracts documented and tested
- **Repository hygiene** — formatting passes; compilation passes with zero warnings; Credo
  strict passes; doctrine gates pass; no unrelated files modified; no stale generated
  artifacts remain; git diff coherent and reviewable; no TODO/FIXME placeholder remains for
  required work

## Output Structure

The output structure mirrors the mission template's required final output (prompt
Section 17) verbatim in shape — this command does not introduce its own output schema.

### Mission Result
```
STATUS: VERIFIED | PARTIALLY VERIFIED | BLOCKED
```
`VERIFIED` may only be used when every blocking acceptance criterion (Quality Gates above)
passed.

### Implemented Changes
```yaml
implemented_changes:
  - change: "Added @spec and typed error tuples to SourcesLoader.discover/1"
    files:
      - "apps/prismatic/lib/prismatic/osint/sources_loader.ex"
    behavior: "Meilisearch/git-trees discovery now returns typed {:ok, [source()]} | {:error, discovery_error()}"
    reason: "Root cause: undocumented map() return hid malformed-source failures from callers"
```

### Doctrine Compliance Table
```yaml
doctrine_compliance:
  - doctrine: "M5M"
    applicability: "APPLICABLE"
    evidence: "apps/prismatic/lib/prismatic/osint/sources_loader.ex:42-88"
    validation: "mix check.doctrines --fast"
    status: "VERIFIED"
  - doctrine: "TACH"
    applicability: "APPLICABLE"
    evidence: "apps/prismatic/test/prismatic/osint/sources_loader_meilisearch_regression_test.exs"
    validation: "mix test apps/prismatic/test/prismatic/osint/sources_loader_meilisearch_regression_test.exs"
    status: "VERIFIED"
  - doctrine: "ZERO"
    applicability: "APPLICABLE"
    evidence: "no bare rescue introduced; explicit {:error, reason} tuples"
    validation: "mix check.doctrines"
    status: "VERIFIED"
  # ... one row per applicable pillar, minimum: M5M, TACH, ZERO, DOCS, SEAL, PERF, CZE, BURL, CDUP, TEAM, SCTX
```

### Type Safety Report
```yaml
type_safety:
  new_or_changed_specs: 6
  new_typedocs: 2
  dialyzer_result: "mix dialyzer — 0 new warnings"
  remaining_limitations: "NONE"
```

### Test Evidence
```yaml
test_evidence:
  - command: "mix test apps/prismatic/test/prismatic/osint/sources_loader_meilisearch_regression_test.exs"
    scope: "focused regression"
    result: "PASS"
    test_count: 4
    failures: 0
  - command: "mix test"
    scope: "umbrella"
    result: "PASS"
    test_count: 6558
    failures: 0
```

### Documentation Evidence
```yaml
documentation_evidence:
  files_updated:
    - "apps/prismatic/lib/prismatic/osint/sources_loader.ex (@moduledoc, @doc)"
  exdoc_build: "mix docs — PASS, 0 broken links"
  example_validation: "PASS"
  registry_consistency: "PASS"
```

### Security and Performance
```yaml
security_performance:
  security_review: "Trust boundary: Meilisearch HTTP client input; validated response shape before use"
  security_commands: "mix sobelow — no new findings"
  performance_assessment: "No hot-path change; discovery runs at boot, not request path"
  benchmark_results: "NOT APPLICABLE — no measured hot path introduced"
```

### Completion Declaration
```
MISSION VERIFIED: all applicable implementation, typing, testing, documentation, doctrine,
security, performance, and repository-consistency gates passed.
```
or
```
MISSION NOT VERIFIED: one or more blocking gates remain. The work must not be marked complete.
```

## Error Handling

### Common Error Scenarios
- **Prompt template missing or moved** — `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md`
  not found at the expected path; command must fail closed rather than fabricate mission content
- **Empty or ambiguous task description** — insufficient detail to populate Section 19
  meaningfully; command must request clarification rather than guess scope
- **Doctrine policy not locatable** — a pillar referenced in prompt Section 1 has no
  discoverable canonical definition in the repository; this must be reported as a BLOCKED
  precondition, not silently skipped
- **Validation command unavailable** — a mix task listed in prompt Section 7.6 does not exist
  in this repository/app; report as NOT APPLICABLE, never fabricate a passing result
- **Blocking gate failure at Stage 6** — one or more required quality gates fail; mission
  must report `STATUS: BLOCKED` or `PARTIALLY VERIFIED`, never `VERIFIED`

### Recovery Procedures
- If the prompt template is missing, halt and report the expected path; do not reconstruct the
  mission from memory
- If a doctrine policy cannot be located, escalate for human clarification before proceeding
  with that pillar's requirements
- If a blocking gate fails, follow the mission's own re-evaluation loop (prompt Section 2.4)
  to diagnose root cause before attempting a fix; do not bypass the gate
- If scope turns out to be larger than the initial impact map suggested, expand the plan
  per Stage 3 rather than truncating the mission to fit a smaller scope

## Integration Points

### Mix Tasks (per prompt Section 7.6)
- `mix format --check-formatted` — formatting gate
- `mix compile --warnings-as-errors` — zero-warning compilation gate
- `mix test` (focused, per-app, and full-suite invocations) — test validation
- `mix credo --strict` — static analysis / style gate
- `mix dialyzer` — type-safety gate
- `mix check.doctrines` (and `--fast` variant) — doctrine compliance gate
- Additional repository-specific validators discovered during policy inspection, where actually
  present: `mix quality.gates.check --fast`, `mix health.score`,
  `mix prismatic.stats.validate`, `mix deps.audit`, `mix sobelow`, `mix hex.audit`, `mix docs`

### AIAD Ecosystem
- **Prompt source of truth** — `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md`
  (standalone template, not part of the route-align `PROMPT_REGISTRY.md` family)
- **Doctrine policies** — `.aiad/policies/**`, one policy file per pillar referenced in the
  `dependencies.policies` list above
- **Enforcement protocols** — `.claude/modules/reference/protocols/core-enforcement-protocols.md`
- **Registries** — `.claude/AGENT_REGISTRY.md`, `.claude/COMMAND_REGISTRY.md` must be kept
  consistent with any changes this mission makes to agents or commands
- **Session context** — mission findings and completion status should be recorded per the
  SCTX doctrine (`.claude/session-context/YYYY-MM-DD-{slug}.md`)

## Security Considerations

Per prompt Section 6.5, every changed trust boundary touched during the mission must be
reviewed for: authentication, authorization, input validation, output encoding, secret
handling, path validation, SSRF exposure, command execution, atom creation, deserialization,
SQL/query construction, file access, tenant isolation, CSRF, XSS, CSP, rate limiting, logging
redaction, auditability, privilege escalation, and unsafe defaults. Repository-approved
security validators (e.g. `mix sobelow`) must be run, and any security-sensitive code requires
an explicit threat model, negative tests, abuse-case tests, and documentation — this mission
does not weaken that requirement, it enforces it as a blocking Stage 5/Stage 6 gate.

## Performance Impact

This is an intentionally expensive, potentially long-running mission — it is the opposite of
a fast command:

- **Discovery time** — minutes to tens of minutes, proportional to repository size and the
  breadth of the impact map (prompt Section 3.4)
- **Execution time** — highly task-dependent; a narrow single-module fix may complete in under
  an hour, while a repository-wide doctrine sweep can reasonably take several hours across the
  full seven-stage protocol (prompt Section 14), including full-suite runs (`mix test`,
  `mix dialyzer`, `mix credo --strict`) at Stage 6
- **Runtime impact** — no impact on running production systems; all work is source-tree and
  CI-local unless the task itself is a deployment/release change (prompt Section 11)
  in which case that section's clean-environment verification applies
- **No performance shortcuts** — per prompt Section 6.6, this mission forbids claiming
  performance improvements without measurement; benchmarking itself adds to total mission time
  when hot paths are in scope

## Related Commands

- `/route-align` — narrower, faster route-topology-focused alignment command; use when the
  task is scoped to route/layout/pipeline consistency rather than full-repository doctrine
  enforcement
- `/fix` — targeted bug resolution with regression prevention; use for a single, well-bounded
  defect rather than an exhaustive repository-wide pass
- `/architect` — strategic architecture decisions and ADR generation; useful as an upstream
  input to `/doctrine-mission` when the task requires a design decision before implementation
- `/review` — code review and quality validation; useful as an independent check after a
  `/doctrine-mission` run
- `/quality-enforce` — technical-debt-focused Quality Debt Points elimination; overlaps with
  this command's Stage 5/6 hardening but does not perform the full mission's discovery,
  contract-definition, and documentation-enforcement stages
- `/test` — standalone test generation; used internally as part of this mission's Stage 2/3
  test-matrix implementation

## Examples

### Narrow, Well-Bounded Task
```bash
/doctrine-mission "Fix the sources_loader.ex Meilisearch git-trees discovery regression" \
  --requirements "must return typed {:ok, [source()]} | {:error, discovery_error()}; add regression test that fails before fix" \
  --constraints "no changes to sources.yaml schema"
```

### Dry Run Before Committing to a Long Execution
```bash
/doctrine-mission "Bring apps/prismatic_core/git_trees.ex to full doctrine compliance" --dry-run
# Renders the fully-substituted 20-section mission prompt for human review
# No repository changes are made
```

### Explicit Out-of-Scope Boundary
```bash
/doctrine-mission "Add @spec coverage across apps/prismatic/lib/prismatic/osint" \
  --out-of-scope "unrelated OSINT adapter registration changes; UI layer" \
  --constraints "must not alter public API of SourcesLoader"
```

## Best Practices

1. **Use `--dry-run` first** on any task whose scope is not already tightly bounded — the
   assembled prompt is the actual contract the mission will execute against; review it before
   committing hours of execution time
2. **Write task descriptions as concretely as the prompt template expects** — file paths,
   modules, and symptoms, not vague goals; the mission's own Stage 0/1 discovery depends on a
   clear starting point
3. **Always state `--out-of-scope` explicitly** rather than leaving it to default to `"NONE"`
   when there genuinely are boundaries — the mission otherwise treats the entire affected
   surface as in-scope per its own impact-map discovery (prompt Section 3.4)
4. **Do not invoke this command for small, single-file fixes** — use `/fix` or `/route-align`
   instead; this command's seven-stage protocol and full-suite validation gates are only
   proportionate for genuinely repository-wide or cross-cutting doctrine work
5. **Treat `PARTIALLY VERIFIED` and `BLOCKED` results as real outcomes, not failures of the
   command** — the mission template explicitly forbids converting partial verification into
   `VERIFIED` for rhetorical convenience (prompt Section 2.1); remaining issues must be
   resolved in a follow-up invocation, not hidden
6. **Do not run this command inside the shared root working copy** — per this platform's
   Worktree Operating System doctrine, create a dedicated `git worktree` first
   (`just wt-new claude <slug>`), since this mission touches source, tests, docs, and
   registries across a wide surface

---

**Version**: 1.0.0
**Created**: 2026-07-13
**Authority**: COORDINATOR
**Domain**: quality_enforcement
**Agent**: doctrine-enforcement-orchestrator
**Prompt source**: `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md`
