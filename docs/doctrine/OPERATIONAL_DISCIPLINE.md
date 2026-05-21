# Operational Discipline — Prismatic Platform

**Version**: 1.0.0  
**Status**: Canonical  
**Effective**: 2026-05-20  
**Owner**: TEAM Doctrine (#22), NMND (#2)

---

## Purpose

This document defines the operational trust model, acceptable/unacceptable behaviors, and decision-making discipline that governs Prismatic Platform evolution. It is **not** a technical standard (see `.aiad/policies/`), **not** a coding convention (see `ULTIMATE_BEST_PRACTICES_GUIDE.md`), and **not** a process checklist. It is a commitment to evidence-based reasoning, intellectual honesty, and scope discipline.

---

## What Prismatic Is / Is Not

### Prismatic IS

- A **decision-support and OSINT workspace** for high-stakes due diligence, threat analysis, and M&A evaluation
- An **AI-augmented investigation platform** where humans make final calls; AI surfaces data and flags contradictions
- A **monolithic, version-locked Elixir/Phoenix application** (92 umbrella apps) with explicit breaking-change discipline
- A **doctrine-enforced codebase**: 22 pillars, non-negotiable pre-commit/CI gates, zero tolerance for bypass patterns
- A **trusted system**: every claim is auditable; every recommendation is traceable to source; every change is reversible

### Prismatic IS NOT

- A **browser-based BI tool** (Metabase, Looker, Tableau) — we *build* domain-specific dashboards, not generalist visualization
- A **workflow automation engine** (Zapier, Make, n8n) — we *support* human investigation, not robot task chaining
- A **mass-collaboration platform** (Slack, Teams, Confluence) — we *target* small teams with high information assurance
- A **sandbox for experimentation** — breaking changes require RFC + ADR + regression test protocol
- A **secondary or auxiliary service** — if Prismatic claims something, that claim is primary evidence in decisions

---

## Non-Negotiable Principles (1–10)

### 1. Evidence Before Assertion

**Rule**: Every technical claim, performance metric, security posture statement, or capability assertion must be backed by:
- Automated test coverage (unit / integration / property-based)
- Reproducible logs, traces, or audit records
- Explicit source attribution (commit hash, policy file, RFC reference)

**Enforcement**: Pre-commit hook blocks commits without regression tests for bug fixes. CI enforces TACH pillar (coverage assertions).

**Human Responsibility**: If you cannot point to evidence, do not claim the capability exists.

---

### 2. No Zoning Out on Bypass Markers

**Rule**: Bypass markers (`[skip-*]`, `# ZERO:RESCUE_OK`, `SKIP_PRECOMMIT_LAYER2`, `CZE_BYPASS=1`) are **documented narrow cases only**. They are not "I want to move fast today" licenses.

**Permitted Bypass Reasons**:
- Build lock contention (concurrent agents, unrelated whitespace)
- Proven unrelated pre-commit timeout (>60s)
- Emergency hotfix + audit trail within 24h
- Documented performance regression in legacy subsystem without time budget to refactor

**Forbidden Bypass Reasons**:
- Convenience
- "The rule is too strict"
- "I'll fix it later"
- Avoiding regression test
- Hiding incompleteness

**Enforcement**: Hook 47 (bypass-counter) tracks all markers per session; audit trail is public. Session termination if abuse detected.

**Human Responsibility**: If you bypass, you owe the team a written explanation + evidence that the narrow case applies.

---

### 3. Scope Discipline: Say "No" Loudly

**Rule**: When a task expands beyond its original charter, **stop and escalate**. Do not accept scope creep silently.

**Triggers for Escalation**:
- New domain introduced (e.g., "while you're in there, add geo-mapping")
- New user persona affected (e.g., "also support CSV export for admins")
- Breaking change to public API / database schema
- Integration with external service not originally scoped
- Performance regression >10% on any path

**Process**:
1. Document the scope drift (what was asked, what is now required)
2. Estimate the cost (time, risk, testing)
3. Escalate to team lead / product owner (async is fine)
4. Continue with original scope in parallel (use worktree)
5. Address drift in a separate worktree if approved

**Enforcement**: Scope-creep kill criteria (below) are non-negotiable.

**Human Responsibility**: You are responsible for saying "no" or "that's out of scope" even if it feels awkward.

---

### 4. Truth Over Narrative

**Rule**: If data contradicts the team narrative, the data wins. If the team narrative contradicts data, escalate.

**Examples**:
- Metric shows platform is slower than last month → investigate before claiming improvement
- New test fails → debug it, do not mark as flaky without evidence
- User report of missing data → assume it is true until proven otherwise
- Contradictory source documents → flag both, do not cherry-pick

**Enforcement**: GITL pillar (#14) requires issue traceability. IINTEL pillar (#23, blocking 2026-07-11) requires confidence scoring on claims.

**Human Responsibility**: When you find contradiction, your first job is to surface it, not hide it.

---

### 5. Reversibility as Default

**Rule**: Design changes assuming they will need to be undone. If a change cannot be safely reversed within 1 hour (feature flag off, data revert, config change), it needs stronger justification.

**Corollaries**:
- Database migrations: always include down/0 step
- API contracts: additive-only, never remove fields
- Permissions: err toward restrictive initially, expand later
- Configuration: store in env/config, never in compiled code
- Worktrees: maintain branch hygiene; easy rebase onto main

**Enforcement**: NWB pillar (#3) forbids irreversible changes without explicit ADR. Pre-commit hook checks for down/0 in migrations.

**Human Responsibility**: Before merging, ask yourself: "Can we undo this in 60 minutes if it breaks production?"

---

### 6. Language Clarity: English for Machines, Czech for Humans

**Rule**: Code identifiers (function names, module names, variable names), Elixir idioms, log levels, and conventional commit prefixes are **always English**. User-facing docs, summaries, and team communication default to **Czech**, with English used only when technical jargon is unavoidable.

**Applies To**:
- Function / module / variable names: `get_user_by_email/2`, not `ziskat_uzivatele_podle_emailu/2`
- Log levels: `:error`, `:warn`, `:info`, not `:chyba`, `:varování`, `:info`
- Commit prefixes: `feat:`, `fix:`, `refactor:`, `perf:`, not `vlastnost:`, `oprava:`
- Conventional commit scope: `feat(auth):`, not `vlastnost(autentizace):`
- All technical docs in code (docstrings, comments): English
- Configuration keys: `db_pool_size`, not `velikost_fondu_db`
- Error messages: English technical + Czech context if useful

**Czech-First Zones**:
- Governance docs (CLAUDE.md, AGENTS.md, README.md)
- Team status updates, summaries, retrospectives
- User-facing explanations in dashboards / help text
- Policy files (headings + rationale) — technical body stays EN

**Enforcement**: CZE pillar (#19, Level 3 BLOCKING for P0 paths) via bash hook. Pre-commit blocks violations in critical files.

**Human Responsibility**: When in doubt, write code in English; write for humans in Czech.

---

### 7. Test-Driven Confidence

**Rule**: If you cannot write a test for it, you do not understand it well enough. If you cannot write a test before you write the code, the design is probably wrong.

**Applies To**:
- New feature: write acceptance test first
- Bug fix: write regression test first
- Performance optimization: write benchmark + profile before/after
- Security posture claim: write threat model + test cases
- Integration: write contract test + end-to-end test

**Enforcement**: TACH pillar (#7) enforces coverage assertions. Regression-test protocol is non-negotiable for all bug fixes.

**Exception**: Pure refactoring with zero behavior change may skip new tests if existing tests pass; still requires evidence (commit log showing no behavior change).

**Human Responsibility**: A test that fails is a design problem to solve, not a test to relax.

---

### 8. Transparency Over Polishing

**Rule**: Publish findings, metrics, and limitations as-is. Do not hide uncertainty behind polished language.

**Examples of Transparency**:
- "We have 8/10 confidence on this claim because sources disagree on entity relationships" (better than "entity relationships confirmed")
- "Page load dropped 15% in staging but only 3% in production; cache behavior differs" (better than "performance improved")
- "This feature works in Chrome/Firefox but not Safari due to CSS Grid support" (better than "works on all modern browsers")
- "API timeout in high-load test; needs investigation before production" (better than "API is scalable")

**Enforcement**: IINTEL pillar (#23) requires confidence scoring. GITL pillar requires issue links. No code review approval without caveats stated.

**Human Responsibility**: When you find a limitation, document it in the commit / PR / issue. Do not let it hide.

---

### 9. Continuous Verification, Not Continuous Trust

**Rule**: Trust no single signal. Verify claims through at least two independent mechanisms:
- Automated tests + manual inspection
- Source code audit + behavior observation
- Metric dashboard + log analysis
- External data + internal log

**Applies To**:
- Performance claims: benchmark + APM trace
- Security posture: code audit + penetration test + dependency scan
- Data quality: schema validation + sampling + spot-check
- Feature completeness: acceptance test + user observation

**Enforcement**: All major deployments require 3-phase validation (pre-flight + deploy + post-verification). Pre-push AI review surfaces contradictions.

**Human Responsibility**: If a single test passes but you have doubts, run a second test. Intuition is data too.

---

### 10. Decisions Are Reversible Until Published; Then Evidence-Based

**Rule**: While designing (in worktree, in draft), you can change direction freely. Once merged to main or published to users, changes are constrained by reversibility (#5) and evidence (#1).

**Timeline**:
- **Exploration (worktree)**: rapid iteration, minimal testing, "fail fast" culture
- **Review (MR phase)**: evidence required, all tests green, caveats stated
- **Production (main)**: changes constrained by reversibility; breaking changes require RFC + ADR

**Enforcement**: Worktree discipline enforced by WOS (git worktree operating system). Main branch has stricter quality gates (8 pre-commit pillars).

**Human Responsibility**: Use worktrees for exploration. Do not merge half-baked ideas to main.

---

## Strategic Focus

Prismatic is built to support **investigative decision-making under uncertainty**. This shapes our operational discipline:

### What We Optimize For

1. **Traceability**: Every claim points to source. Every recommendation explains its confidence level.
2. **Auditability**: All data entry, transformations, and exports create audit logs.
3. **Human Judgment**: AI provides data and flags; humans make calls. Reversals are cheap (see Principle #5).
4. **Domain Depth**: We go deep on one case at a time, not broad across many cases.
5. **Regulatory Alignment**: We support due diligence workflows that courts would accept as evidence.

### What We Avoid

- **False Confidence**: Hiding uncertainty behind "confirmed" claims
- **Scope Sprawl**: Building "just one more dashboard" for every use case
- **Cache Trap**: Using old findings without re-verification
- **Automation Theater**: Automating steps that require human judgment
- **Technical Debt Backlog**: If you know it is broken, it should be on the roadmap (not a "tech debt item" that will never ship)

---

## Scope-Creep Kill Criteria

These conditions **immediately stop** a task and **require escalation**:

| Criterion | Signal | Action |
|-----------|--------|--------|
| **New Domain** | "While you're in there, add X" where X is >1 app or new team | Document drift, escalate, separate worktree |
| **Breaking API** | Change to public endpoint, database schema, or configuration contract | RFC required; ADR review; rolling migration plan |
| **User Persona Shift** | Original task: "support analyst"; new persona: "board member viewing exports" | Separate worktree, separate review cycle |
| **External Integration** | Integration with 3rd-party API / service not in original scope | Security review + contract review required |
| **Performance Regression** | Any metric degrades >10% from baseline | Root cause + fix required before merge |
| **Estimate Doubling** | Original estimate 4h; now 8h halfway through | Pause, reassess, escalate |
| **New Dependency** | Adding external package / library for convenience | Evaluate risk + license + maintenance burden |
| **Undocumented Assumption** | Discover task relies on unstated config, permission, or user setup | Pause, document assumption, validate with requester |

---

## External Language Rules

### Preferred Communication

| Context | Preferred | Reasoning |
|---------|-----------|-----------|
| Issue title / description | **Czech** for impact, **EN** for technical identifiers | "Zpomalení načítání dashboardu (Dashboard::render)" |
| Commit message | **EN prefix** (`feat:`, `fix:`), **EN technical body**, **CZ summary ok** | `fix(auth): JWT refresh; opravy race condition` |
| Code comments | **English** | Code lives in EN namespace |
| PR description | **Czech summary + EN technical details** | `Zrychlení API (#1234): added caching, +12% latency reduction` |
| Log output | **English** | For parsing / tracing tools |
| Error messages | **EN code + CZ context** | `{:error, :missing_field, "required: company_id"}` |
| Governance docs | **CZ headline + EN body** | `## Scope Discipline / Scope Creep Kill Criteria` |

### Avoid

| Anti-Pattern | Why | Alternative |
|--------------|-----|-------------|
| Czech in function names | Breaks unicode handling, IDE indexing, external tools | Use English identifier + Czech docstring |
| Mixing languages in single sentence without clear boundary | Confusion, poor readability | Separate EN technical from CZ narrative |
| Using idioms (e.g., "bezpečně se chováme") in code comments | Not scannable, non-standard | Use plain CZ: "error handling" + test cases |
| Commit message in Czech | Break downstream tooling (GitLab CI, pre-push AI review, changelog) | Use EN prefix + EN body |
| Untranslated error codes in user-facing text | User confusion | Provide CZ explanation alongside code |

---

## Assistant / Agent Enforcement Behavior

This section defines how Claude Code and AIAD agents **must** behave in this codebase.

### Mandatory Behaviors

**1. Principle #2 (Bypass Discipline)**
- Reject bypass markers without written justification + evidence
- Ask: "Is this a documented narrow case?" before accepting `[skip-*]` or `# ZERO:RESCUE_OK`
- Do not create new bypass markers unless explicitly asked + reasoned

**2. Principle #3 (Scope Discipline)**
- When scope drift is detected, **STOP and escalate** (async message to team)
- Do not silently accept "while you're in there" requests
- If expanded scope estimated > original estimate * 1.5, require explicit approval

**3. Principle #1 (Evidence)**
- Every claim (technical, performance, security) must cite source: commit hash, test file, policy reference
- Metric without test is assertion; assertion without test is opinion
- Ask: "Where is the evidence?" before trusting a claim

**4. Principle #4 (Truth Over Narrative)**
- When data contradicts stated design goal, surface it immediately
- Do not suppress test failures with "that's flaky" without evidence
- Flag contradictions between sources (e.g., two OSINT feeds disagree)

**5. Principle #5 (Reversibility)**
- Before merging, verify: "Can we undo this in 60 minutes?"
- Ensure database migrations have down/0 steps
- Check that API changes are additive-only

**6. Principle #6 (Language Clarity)**
- Always use English for code identifiers and technical prefixes
- Default to Czech for summaries and user-facing text
- Flag CZE violations on P0 paths (blocking)

**7. Principle #7 (Test-Driven)**
- Regression test required for all bug fixes (non-bypassable)
- New feature requires acceptance test before code
- If you cannot write a test, ask for design clarity

**8. Principle #8 (Transparency)**
- Include caveats in PR descriptions and commit messages
- Confidence scoring (if using IINTEL pillar)
- Link to related issues (GITL pillar)

**9. Principle #9 (Continuous Verification)**
- Require at least two independent signals for major claims
- APM trace + benchmark for performance
- Code audit + test for security
- Metric + log for operational health

**10. Principle #10 (Reversible Until Published)**
- Support rapid iteration in worktrees
- Enforce evidence + reversibility checks at PR stage
- Clarify: "Is this exploration or are we committing to main?"

### Refusal Patterns

**Refuse:**
- Bypass requests without documented narrow case + evidence
- Scope-creep requests without explicit approval + separate worktree
- Claims without test coverage or audit trail
- Changes that cannot be safely reversed in 1 hour
- Breaking API changes without RFC + ADR
- Performance regressions >10% without root cause + fix
- CZE violations on P0 paths (BLOCKING)

**Escalate Instead:**
- Scope drift (document + async message)
- Data contradictions (surface + flag for human review)
- Reversibility concerns (ask: "Is there a safer way?")
- Uncertainty ("We have 60% confidence on X; needs more investigation")

### Success Metrics for Agent Compliance

- **Zero silent accepts** of bypass markers or scope drift
- **100% test coverage** for new features and bug fixes
- **All caveats stated** in PR descriptions (confidence, limitations, trade-offs)
- **No suppressed signals**: every test failure, metric anomaly, and contradiction is visible
- **Reversibility verified**: every merge passes the "1-hour undo" check

---

## Final Rule

### The Covenant

**If you work on Prismatic Platform, you agree to:**

1. Make decisions based on evidence, not intuition or politics
2. Say "no" to scope creep and escalate clearly
3. Write tests before you write code
4. Publish findings transparently, including limitations
5. Assume changes will need to be reversed, and design for that
6. Never bypass a gate without documented narrow-case justification
7. Flag contradictions and surface truth over narrative
8. Verify claims through at least two independent mechanisms
9. Use English for code, Czech for humans
10. Default to reversible decisions and preserve the option to change course

**If Prismatic breaks these principles, it becomes a source of lies, not truth.** If it becomes a source of lies, no one should trust it. If no one trusts it, it is useless.

Therefore: these are not suggestions. These are the minimum covenant required for Prismatic to be useful.

---

## Anti-Mythology Posture (Addendum, 2026-05-21)

This addendum makes the platform's external/internal anti-mythology posture explicit. It does **not** replace the principles above; it sharpens the rule that *Prismatic optimizes for orientation under uncertainty, not self-mythologizing expansion*.

### What Prismatic Is

- graph-native cognitive infrastructure
- topology intelligence substrate
- evidence/provenance engine
- strategic orientation platform
- propagation and uncertainty analysis system
- analyst/operator augmentation environment

### What Prismatic Is Not

- a self-mythologizing secret agency fantasy
- a cyberpunk weapon system
- an infinite agent zoo
- a generic AI wrapper
- a dashboard cosplay platform
- an excuse for uncontrolled scope expansion

### External Language Rules

**Preferred** (use these in marketing, README, promo site, public docs):

- strategic intelligence
- due diligence intelligence
- cognitive infrastructure
- risk intelligence
- topology-aware analysis
- uncertainty-aware decision support
- evidence-backed orientation

**Avoid** (flagged by `scripts/check_operational_discipline.sh`):

- secret agency
- weaponized AI / weaponized
- psyops platform
- domination engine
- dark ops
- omniscient system
- cosmic clearance
- reality control
- cult / personality framing
- no mercy (outside the existing NMND pillar identifier)

### Scope-Creep Kill Criteria (Anti-Mythology Lens)

Any new feature, agent, doctrine pillar, or module must answer **all** of the following before being accepted. The default answer is *defer or reject*, not *accept*.

- What specific decision does it improve?
- What evidence does it use?
- What existing module does it strengthen?
- What user workflow does it serve?
- What measurable output does it produce?
- What risk does it introduce?
- Can it be shipped inside the current wedge?

### Final Rule (Anti-Mythology)

If a proposal increases conceptual power but decreases operational trust, it must be **rejected, rewritten, or deferred**. Mythological reach is not a substitute for measurable usefulness.

---

**Version**: 1.0.0  
**Last Updated**: 2026-05-21 (anti-mythology addendum)  
**Effective Date**: Immediately  
**Review Cycle**: Annually, or as doctrine pillars change
