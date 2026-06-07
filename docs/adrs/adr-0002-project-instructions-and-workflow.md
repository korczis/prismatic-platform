# ADR-0002: Project Instructions & Workflow

**Status:** Accepted  
**Date:** 2025-08-23  
**Authors:** Tomáš Korčák, Prismatic Core Team  
**Reviewers:** Prismatic Core Team  
**Supersedes:** None  
**Superseded by:** None  

---

## 📋 Overview

The Prismatic project must follow a deliberate, structured workflow known as the **alpine-climbing model**.  

This workflow enforces incremental, safe, and testable steps for development. Each action is small, reviewable, and aligned before code is written.  

In practice, this means that all work flows through a sequence: **Alignment Summary → Report → Implementation → Verification → Reflection**. No code is written until the decision is clarified and agreed. This avoids wasted work, incoherent design, and architectural drift. The workflow balances rigor with agility: fast enough to keep momentum, strict enough to prevent chaos. It acts as the **coordination fabric** for developers, LLM agents, and stakeholders, keeping everyone “on the same rope” as we ascend the complexity of Prismatic.

---

## 📜 Context

Prismatic is too complex to develop ad-hoc.  

Without a shared, enforced workflow, the system risks fragmentation, regressions, and unreproducible outcomes.  

The system integrates multiple advanced components: agent societies, recursive reasoning engines, blackboard memory, traits and modalities, LLM clients, simulation dashboards, and more. Each decision has systemic consequences. In conventional projects, agile “move fast and break things” may suffice. In Prismatic, this approach would introduce incoherence and undermine trust in the system. To prevent this, we needed a workflow that enforced **discipline, visibility, and incremental safety**. The alpine-climbing metaphor was chosen: small steps, constant belays, shared checkpoints. This workflow makes architectural development reproducible and epistemically safe.

---

## 🎯 Decision

Adopt the **alpine-climbing workflow** as the official project process.  

All contributions, human or agent-generated, must follow this sequence.  

The workflow enforces these rules:  
- **No code until aligned.** Alignment summaries capture goals, architecture, steps, integration, and prerequisites.  
- **Reports after every step.** Each phase produces a `:report` (short summary, metrics, backlog updates).  
- **Traceability required.** Every artifact is reproducible and self-contained.  
- **No leaps of faith.** Work progresses in small, testable increments.  
- **Metrics tracked.** Each step logs time, issues, lessons, coverage, dependencies.  
- **LLM-safe.** Prompts, personas, and instructions are consistent with agent reasoning.  
This decision codifies workflow discipline into the project’s DNA, ensuring that pace never outruns coherence.

---

## 🔄 Alternatives Considered

We could have chosen looser or heavier workflows.  

Both extremes (ad-hoc hacking or heavyweight process) were rejected.  

**Option A: Ad-hoc / freestyle development**  
- Pros: maximum flexibility and speed.  
- Cons: incoherence, regressions, hard to onboard, decisions lost in chats.  
- Verdict: Unsafe for a system this complex.  

**Option B: Heavyweight process (waterfall, PRDs, committees)**  
- Pros: strong governance, clarity.  
- Cons: too slow, too rigid, kills experimentation.  
- Verdict: Impractical for an evolving research/engineering hybrid project.  

**Option C: Alpine-climbing workflow (chosen)**  
- Pros: disciplined, incremental, traceable, adaptable, reproducible.  
- Cons: requires learning curve, sometimes feels slower.  
- Verdict: Best balance between rigor and agility.

---

## ✅ Consequences

Development becomes structured, safe, but occasionally feels constrained.  

The cost is higher upfront alignment; the benefit is long-term architectural integrity.  

**Positive outcomes:**  
- Every decision is recorded and explained.  
- Small, safe increments prevent large-scale failures.  
- Easier onboarding: new developers can trace reasoning.  
- Reports and metrics create living documentation.  
- LLM agents can safely participate in the workflow.  

**Trade-offs / risks:**  
- Developers accustomed to “move fast” may resist discipline.  
- Alignment phase may feel like overhead.  
- Metrics tracking requires cultural buy-in.  

Overall, these consequences are acceptable. The workflow strengthens both technical and epistemic trust in Prismatic.

---

## 🛠 Implementation Plan

1. Adopt this ADR as binding across the project.  
2. Document workflow in `PROJECT_INSTRUCTIONS.md`.  
3. Encode commands (`:align`, `:report`, `:test`, `:diff`) into dev tooling.  
4. Train all contributors (human + agent) to follow the sequence.  
5. Integrate CI gates: block merges without Alignment + Report evidence.  
6. Periodically review workflow adherence (quarterly).  

---

## 📈 Success Metrics

- **Adherence rate**: ≥ 95% of commits follow Alignment → Report → Implementation pattern.  
- **Traceability**: 100% of architectural changes link to an ADR or Alignment Summary.  
- **Report frequency**: Every step ends with a `:report`.  
- **Coverage**: Metrics consistently logged (LOC diffs, test coverage, time spent).  
- **Agent-safety**: All prompts/persona invocations reproducible and self-contained.  

---

## 📚 References

- [`PROJECT_INSTRUCTIONS.md`](../PROJECT_INSTRUCTIONS.md)  
- [`COMMANDS.md`](../COMMANDS.md) — command workflow integration  
- [`SYSTEM_INSTRUCTIONS.md`](../root/SYSTEM_INSTRUCTIONS.md)  
- ADR-0001 (Core System Instructions)  
- Agile / ADR literature (Nygard’s ADRs, Kleppmann’s governance models)  

---

## 📦 Appendices

- **Appendix A:** Alpine climbing metaphor explained — belays, checkpoints, small steps.  
- **Appendix B:** Example workflow trace: `:align` → `:report` → `:test` → implementation.  
- **Appendix C:** CI enforcement rules (alignment check, doc coverage, metric gates).  

---

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
