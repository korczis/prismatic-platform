# ADR-0001: Core System Instructions

**Date:** 2024-08-23
**Status:** Accepted
**Commit Hash:** [Updated automatically]

## Metadata

**Tags:** [architecture, core, foundational, non-negotiable]
**Related Versions:** [0.1.0, 0.2.0, 0.2.1]
**Changelog Impact:** high
**User Groups Affected:** [developers, managers, end-users]
**Authors:** Tomáš Korčák, Prismatic Core Team
**Reviewers:** Prismatic Core Team

## Summary

The system must follow strict, non-negotiable rules to ensure quality, reproducibility, and safety. These rules define how code is written, documented, tested, and reasoned about in the Sig project, serving as hard constraints rather than guidelines.

## Context

### Problem Statement

The Sig project integrates distributed AI agents, complex architectures, and multiple subsystems. Without strict discipline and enforced constraints, development could fracture into silos or regress into unsafe practices.

### Current State

The project spans agents, blackboards, traits, modalities, reasoning engines, and external integrations. Each subsystem has risks including performance pitfalls, unsafe implementations, incoherent APIs, and ad-hoc documentation.

### Requirements

- Ensure quality and reproducibility across all development
- Prevent fabrication of external modules and dependencies
- Maintain Elixir-first approach with OTP/LiveView
- Provide rich documentation consumable by both humans and LLMs
- Enforce reproducible, self-contained artifacts

## Decision

### Chosen Solution

Implement and enforce Core System Instructions as non-negotiable rules that govern all development activities. These instructions codify principles like "no fabrication," "Elixir-first," "always reproducible," and "no code until aligned."

### Implementation Approach

The Core System Instructions are implemented through:

- Automated validation in CI/CD pipelines
- Code review processes that enforce constraints
- Documentation standards that ensure LLM and human readability
- Mix tasks that validate ADR compliance

## Consequences

### Positive Consequences

- **Quality Assurance**: Strict rules ensure consistent code quality
- **Reproducibility**: All artifacts are reproducible and self-contained
- **Safety**: No fabrication prevents unsafe shortcuts
- **Maintainability**: Consistent structure enables long-term maintenance
- **Agent-Safe Evolution**: Documentation and structure support both human and LLM agents

### Negative Consequences

- **Development Overhead**: Rules may slow initial development
- **Learning Curve**: Developers must learn and follow strict guidelines
- **Rigidity**: May limit some creative solutions

### Neutral Consequences

- **Process Changes**: Requires adjustment to existing development workflows

## 🎯 Decision

Adopt a set of **non-negotiable rules** as Core System Instructions.

Every contributor and automated agent must obey them; they cannot be bypassed.

This decision formalizes principles already implicit in the project. They cover:

- No fabrication of external modules (`Prismatic.*`, `Alaigned.*`, `Kuzu.*`, `Meilisearch.*`)
- Elixir-first (OTP, LiveView, Rustler with safe fallbacks)
- No code written until alignment summaries exist
- Every module has rich `@moduledoc` and tests
- Reproducibility: every artifact must be self-contained
- Ethics & safety: simulations only for qualified professional domains
  These are not mere “best practices” but **contracts**. The system rejects contributions that violate them. This aligns with the alpine-climbing workflow: small, safe, sequential steps, never leaps of faith.

---

## 🔄 Alternatives Considered

We could have kept “soft guidelines” instead of hard rules.

Guidelines alone, however, would lead to uneven adoption, regressions, and incoherent code quality.

**Option A: Pure guidelines** — Pros: flexible, less overhead. Cons: variable quality, erosion of trust, untraceable exceptions.
**Option B: Tooling enforcement only (linters, CI)** — Pros: automated, objective. Cons: cannot capture epistemic rules (no fabrication, agent-safe constraints).
**Option C: Contracts + ADR** ✅ chosen. Pros: formal, enforceable, epistemically safe, LLM-consumable. Cons: more upfront effort, occasional friction.
By explicitly rejecting A and B, we chose enforceable instructions. The cost is slower initial development, but the benefit is uncompromising quality and trustworthiness across decades.

---

## ✅ Consequences

The project will be slower initially but far more resilient.

Developers may feel friction, but the architecture gains safety, reproducibility, and coherence.

**Positive outcomes:**

- Every module is documented, testable, reproducible
- ADRs + @moduledoc + tests align human and agent understanding
- Reduced cognitive debt: no hidden hacks, no implicit contracts
- Trustworthy foundation for simulation in sensitive domains

**Trade-offs / risks:**

- Onboarding requires discipline; not all contributors will adapt
- Some experimentation feels constrained; creative hacks may be rejected
- Enforcement requires tooling and review discipline

Overall, this constraint set is worth it. It encodes culture into code. Without it, Prismatic could not achieve its epistemic and professional goals.

---

## 🛠 Implementation Plan

1. Adopt ADR-0001 as canonical and immutable baseline.
2. Encode rules into:
   - CI gates (doctest coverage, `@moduledoc` presence, linting)
   - ADR template references (all ADRs must check against rules)
   - CONTRIBUTING.md (developer guide)

3. Add automated “violation detectors” (e.g., fabrication guardrails).
4. Periodically review rules in ADRs, but only supersede via new ADRs.

---

## Impact Analysis

### Developer Impact

**What's New for Developers:**

- Strict adherence to "no fabrication" rule prevents unsafe module usage
- Rich @moduledoc documentation required for all modules
- Elixir-first approach with OTP/LiveView patterns enforced
- Alpine-climbing workflow requires alignment before implementation

**Migration Required:**

- All existing modules must have comprehensive @moduledoc
- Test coverage must meet ≥90% threshold
- Remove any fabricated external module dependencies
- Update development workflow to include alignment summaries

### Manager Impact

**What's New for Managers:**

- Guaranteed code quality through enforced standards
- Reproducible artifacts ensure consistent deliverables
- Reduced technical debt through strict discipline
- Enhanced project reliability and maintainability

**Benefits:**

- Lower long-term maintenance costs
- Reduced risk of unsafe implementations
- Better documentation enables knowledge transfer
- Consistent development practices across team

### End User Impact

**What's New for End Users:**

- More reliable and stable application behavior
- Better documented features and functionality
- Safer simulation environments for professional domains
- Consistent user experience across all features

**Migration Required:**

- No direct user migration required
- Improved reliability may enhance user experience
- Professional domain simulations become more trustworthy

## Related Decisions

### Supersedes

- None (foundational ADR)

### Superseded By

- None (active)

### Related

- [ADR-0002](adr-0002-project-instructions-and-workflow.md) - Project Instructions & Workflow
- [ADR-0003](adr-0003-traits-vs-modalities.md) - Traits vs Modalities Design
- [ADR-0004](adr-0004-replay-and-scoring-engine.md) - Replay & Scoring Engine
- [ADR-0005](adr-0005-llm-client-architecture.md) - LLM Client Architecture

### Influences

- All subsequent ADRs must comply with these core instructions
- All implementation decisions must follow these guidelines

## Documentation Updates

### Documentation to Update

- [x] [AGENTS.md](../../AGENTS.md) - Core constraints section
- [x] [README.md](../../README.md) - Project guidelines
- [x] [SYSTEM_INSTRUCTIONS.md](../../SYSTEM_INSTRUCTIONS.md) - System rules
- [x] [PROJECT_INSTRUCTIONS.md](../../PROJECT_INSTRUCTIONS.md) - Workflow rules

### New Documentation Required

- [ ] Developer onboarding guide with core instructions
- [ ] Code review checklist based on constraints
- [ ] Automated validation tool documentation

## 📈 Success Metrics

- **Documentation coverage**: 100% of modules have `@moduledoc` and typespecs.
- **Test coverage**: ≥ 90% with property-based tests on critical modules.
- **Fabrication errors**: 0 accepted PRs that fabricate non-existent modules.
- **Reproducibility**: all artifacts (reports, ADRs, docs) render standalone.
- **LLM readiness**: every ADR and `@moduledoc` parseable by agent.

---

## 📚 References

### Internal Resources

- [`SYSTEM_INSTRUCTIONS.md`](../../SYSTEM_INSTRUCTIONS.md)
- [`PROJECT_INSTRUCTIONS.md`](../../PROJECT_INSTRUCTIONS.md)
- [`DOCUMENTATION_STANDARDS.md`](../../DOCUMENTATION_STANDARDS.md)
- [ADR Template](../../priv/templates/adr-template.md)

### External Resources

- [Alpine Climbing Methodology](https://en.wikipedia.org/wiki/Alpine_climbing)
- [Elixir OTP Design Principles](https://www.erlang.org/doc/design_principles/des_princ.html)
- [Phoenix LiveView Guide](https://hexdocs.pm/phoenix_live_view/)

---

## Changelog Integration

This ADR establishes foundational principles that appear in all subsequent changelogs.

**Template Version:** 1.0
**Last Updated:** [Updated automatically]
**Review Status:** Approved

---

## 📦 Appendices

- **Appendix A:** Example "no fabrication" violation: calling `Prismatic.Blackboard.X` without module defined → blocked.
- **Appendix B:** Example safe `@moduledoc` template.
- **Appendix C:** Alpine workflow checklist (align → report → implement).

---

_This ADR serves as the foundational architectural decision for the Sig project, establishing non-negotiable constraints that ensure quality, reproducibility, and safety across all development activities._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
