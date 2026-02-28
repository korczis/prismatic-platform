# ADR-0004: Replay & Scoring Engine

**Status:** Accepted
**Date:** 2025-08-23
**Authors:** Tomáš Korčák, Prismatic Core Team
**Reviewers:** Prismatic Core Team
**Supersedes:** None
**Superseded by:** None

---

## 📋 Overview

Prismatic requires a **Replay & Scoring Engine** to evaluate agent behavior over time.

The replay engine replays past interactions, measures state changes, and computes scores along cognitive, emotional, and epistemic axes.

This decision establishes a **time-based replay system** integrated with metrics such as trust, escalation, and emotional stability. The replay captures state deltas, allowing post-hoc analysis, training, and visualization. It combines **agent introspection** (modalities, traits) with **timeline analytics** (heatmaps, graphs, KPIs). This ensures simulations are not ephemeral but analyzable, comparable, and improvable.

---

## 📜 Context

Complex multi-agent simulations are not useful unless their outcomes can be measured and understood.

Agents may engage in negotiation, persuasion, or reasoning. Without replay and scoring, outcomes remain anecdotal rather than systematic.

Prismatic simulates scenarios ranging from crisis negotiation to epistemic dilemmas. Each run produces a stream of messages, state changes, and metrics. To compare strategies, detect weaknesses, or train agents, we need reproducible replay. Replay allows us to “rewind the tape,” observe decisions, and evaluate performance. Scoring provides quantitative feedback: how trust evolved, whether escalation was contained, whether epistemic integrity held. Together, replay and scoring turn simulations into a **laboratory for agent cognition**, enabling benchmarking, academic studies, and training use cases.

---

## 🎯 Decision

Adopt a **replay engine with integrated scoring metrics** as a first-class subsystem of Prismatic.

All agent interactions must be replayable, with time-stamped deltas and metric overlays.

The engine includes:

* **Replay Timeline**: chronological view of messages, state changes, and deltas.
* **Metrics Tracking**: trust, escalation, stability, belief strength, modality heatmaps.
* **Scoring Engine**: configurable scoring formulas over traits/modalities.
* **Visualization**: LiveView timeline with overlays (graphs, heatmaps, tooltips).
* **Exports**: CSV, JSON, Markdown reports for post-analysis.

This ensures simulations are not only experiential but also analytically rigorous. Replay becomes a cornerstone of both research and training.

---

## 🔄 Alternatives Considered

We considered lightweight logging, ephemeral dashboards, and static reports.

All were insufficient for the needs of Prismatic.

**Option A: Simple logs only**

* Pros: trivial to implement, low overhead.
* Cons: no structure, no replay, no metrics.
* Verdict: inadequate.

**Option B: Static reports (after-action summaries)**

* Pros: human-readable, simple.
* Cons: no dynamic replay, no timeline exploration.
* Verdict: too limited.

**Option C: Real-time dashboards without replay**

* Pros: engaging during simulation.
* Cons: ephemeral, not reproducible, poor post-hoc analysis.
* Verdict: rejected.

**Option D: Full replay engine with scoring (chosen)**

* Pros: reproducible, analyzable, extensible, benchmarkable.
* Cons: more complex, requires data modeling.
* Verdict: accepted as critical for Prismatic’s epistemic integrity.

---

## ✅ Consequences

Simulations become analyzable and benchmarkable, but complexity increases.

**Positive outcomes:**

* Replay ensures reproducibility of simulations.
* Scoring provides quantitative evaluation across domains.
* Visualizations allow intuitive exploration of state changes.
* Training scenarios become measurable and improvable.
* Academic rigor: reproducible experiments, KPIs, benchmarks.

**Trade-offs / risks:**

* Data modeling overhead: replay must store deltas compactly.
* Scoring subjectivity: formulas may bias results if not transparent.
* UI complexity: timeline + metrics overlays require careful design.

These risks are acceptable. Without replay and scoring, Prismatic would be anecdotal; with them, it becomes systematic.

---

## 🛠 Implementation Plan

1. Define **Replay Data Model**: events, states, deltas, metrics.
2. Implement `Prismatic.Replay` core module: record, store, query events.
3. Implement `Prismatic.Scoring` engine: define metrics, formulas, weights.
4. Integrate modalities/traits into scoring engine.
5. Implement LiveView UI: timeline, overlays, heatmaps, scoring panels.
6. Implement exporters (CSV, JSON, Markdown).
7. Write tests:

   * Property-based tests for scoring monotonicity.
   * Replay integrity checks (state after replay == original).
   * UI snapshot tests.

---

## 📈 Success Metrics

* **Replay integrity**: 100% state reproducibility from event logs.
* **Metrics coverage**: ≥ 90% of modalities and traits mapped to scores.
* **Performance**: replay 10k events < 1s; scoring overhead < 5%.
* **Visualization**: timeline usable in browser at 60 FPS for 1k+ events.
* **Reproducibility**: exported replays identical across runs.
* **Academic rigor**: reports cite clear formulas and KPIs.

---

## 📚 References

* [`STANDARDIZATION_REPORT.md`](../STANDARDIZATION_REPORT.md) — metrics definitions.
* [`DOCUMENTATION_STANDARDS.md`](../DOCUMENTATION_STANDARDS.md)
* ADR-0001 (Core System Instructions)
* ADR-0002 (Workflow)
* ADR-0003 (Traits vs Modalities)
* Crisis Negotiation literature (trust/escalation metrics).
* Simulation-based training methods (after-action review practices).

---

## 📦 Appendices

* **Appendix A:** Example trust escalation curve over 20 turns.
* **Appendix B:** Heatmap layout for replay timeline.
* **Appendix C:** Example exported CSV with time, event, trust, stability.

---

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
