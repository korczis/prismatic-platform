+++
title = "Bifurcation Intelligence vs Sensitivity Analysis"
description = "Sensitivity analysis tells you how much an output moves when an input wiggles. Bifurcation intelligence tells you when the output stops being the same kind of thing. Why this distinction matters for operational decisions, with examples and code references."
date = "2026-05-14"
updated = "2026-05-14"
weight = 40
template = "page.html"

[extra]
comparison_type = "dynamics-paradigm"
left = "Bifurcation Intelligence"
right = "Sensitivity Analysis"
author = "Tomáš Korcak (korczis)"
date_modified = "2026-05-14"
quality_score = 95
academic_tier = "primary"
image = "/images/comparisons/bifurcation-vs-sensitivity.png"
image_alt = "Side-by-side comparison of bifurcation intelligence and sensitivity analysis"
keywords = [
  "bifurcation vs sensitivity", "tipping point vs sensitivity",
  "regime change detection", "operational decision dynamics",
  "scenario analysis vs bifurcation", "phase diagram operations"
]
related_terms = ["bifurcation-intelligence", "monte-carlo-reasoning", "uncertainty-orchestration"]
tags = ["comparison", "dynamics", "bifurcation"]
see_also = ["concepts/bifurcation-intelligence", "concepts/monte-carlo-reasoning"]

search_engine_answer = "Sensitivity analysis computes how much a model output moves when an input is perturbed (the partial derivative ∂y/∂x). It is correct when model response is smooth, the decision is 'which parameters need better measurement?', and the audience is an engineer validating the model. Bifurcation intelligence detects points where system behavior discontinuously changes (stable regime becomes unstable, equilibrium splits into two, oscillation emerges). It is correct when response has suspected discontinuities, the decision is 'where can we live without surprises?', and the cost of crossing an unseen tipping point is catastrophic (sanctions threshold flips false-positive to denial-of-service, moderation cadence flips community to exodus). Sensitivity misses tipping points entirely; bifurcation makes them the headline. Realistic deployment: use sensitivity first (cheaply locate top 3-5 parameters), then bifurcation (find regimes and boundaries)."

key_facts = [
  "Sensitivity analysis computes partial derivatives (local linear influence); bifurcation intelligence detects eigenvalue crossings (global regime change).",
  "Sensitivity output is a ranked list of influential parameters; bifurcation output is a phase diagram with annotated regimes and boundaries.",
  "Sensitivity detects how much output moves; bifurcation detects when output stops being the same kind of thing (discontinuities).",
  "Sensitivity is cheap (one or a few model runs); bifurcation is expensive (ensemble across parameter sweep).",
  "Sensitivity is useful for model validation; bifurcation is useful for operational risk (tipping points, early warning signals).",
  "Sensitivity fails at non-smooth points (derivative undefined); bifurcation detects kinks as headline finding."
]

takeaways = [
  "Use sensitivity analysis first to cheaply identify which parameters have meaningful influence.",
  "Use bifurcation intelligence on top parameters to locate operational boundaries where system behavior changes discontinuously.",
  "Place early-warning monitors near bifurcation boundaries, watching for rising variance and autocorrelation.",
  "When cost of crossing an unseen tipping point is catastrophic, bifurcation intelligence is not optional."
]

search_keywords = [
  "bifurcation vs sensitivity analysis", "tipping points", "regime change detection",
  "parameter sweep", "phase diagrams", "early warning signals", "operational thresholds"
]
+++

## The other thing

**Sensitivity analysis** computes, for each input parameter of a model, how much the model's output moves when that input is perturbed by a small amount. Mathematically it is the partial derivative ∂y/∂x evaluated at the operating point, possibly averaged over a distribution of operating points (global sensitivity analysis, Sobol indices, Morris method). The output is typically a ranked list of parameters by their influence on the model.

Sensitivity analysis is the workhorse of model validation and is the right tool for the problems it was designed for: identifying which parameters need precise measurement, which are statistically irrelevant, and where the model's response is roughly linear.

### Where sensitivity analysis is the right answer

It is the correct tool when:
- The model response is **smooth** in the region of interest.
- The decision is "**which parameters do we need to measure better?**".
- The relevant question is **local** to the operating point.
- The audience needs a **ranked influence list**, not a regime map.

These describe many model-validation tasks in engineering, climate science, epidemiology, and economics. Sensitivity analysis is a settled, useful tool.

## The Prismatic concept

**Bifurcation intelligence** is the detection and operational rendering of points where a system's qualitative behaviour discontinuously changes character — where a stable regime becomes unstable, a single equilibrium splits into two, an oscillation appears, a regime locks in. Where sensitivity analysis asks *how much does the output move?*, bifurcation intelligence asks *when does the output stop being the same kind of thing?*

See [the full concept page](@/concepts/bifurcation-intelligence.md) for mechanism, examples, and code references.

## Side-by-side

| Axis | Sensitivity Analysis | Bifurcation Intelligence |
|------|----------------------|---------------------------|
| **Mathematical primitive** | Partial derivative ∂y/∂x | Eigenvalue crossing of the system Jacobian |
| **What it detects** | Local linear influence | Global qualitative regime change |
| **Output format** | Ranked influence list | Phase diagram with annotated regimes and boundaries |
| **Scale of input perturbation** | Small (linearisation valid) | Sweep across plausible range |
| **Behaviour at non-smoothness** | Misleading (derivative undefined at the kink) | Detects the kink as the headline finding |
| **Useful for early warning** | No (linear extrapolation hides regime change) | Yes (rising variance, autocorrelation, slow recovery) |
| **Useful for hysteresis** | No (one-way derivative) | Yes (alternative stable states with different basins) |
| **Compute cost** | Cheap (one or a few model runs per parameter) | Expensive (ensemble across parameter sweep) |
| **Audience expectation** | "Which parameters matter?" | "Where are the tipping points?" |
| **Failure mode if misapplied** | Misses tipping points entirely | Spurious bifurcations from sampling noise |

## Where each one wins

**Sensitivity analysis wins** when:
- The model response is **smooth**.
- The decision is **"which parameter needs better measurement?"**.
- The compute budget is tight.
- The audience is an engineer or modeller in the *validation* phase.

**Bifurcation intelligence wins** when:
- The model response is **suspected to have discontinuities** (most operational systems do, somewhere).
- The decision is **"where can we live without surprises?"**.
- The cost of crossing an unseen tipping point is **catastrophic** (a sanctions threshold flips false-positive into denial-of-service, a moderation cadence flips healthy community into platform exodus, a supply-chain stress flips a viable supplier into bankruptcy cascade).
- The audience is a **policy-maker** or **risk officer** in the *operation* phase.

## What this comparison is *not* claiming

- It is not claiming that sensitivity analysis is wrong. For its problem class, it is exactly right and much cheaper than the alternative.
- It is not claiming that bifurcation intelligence is novel mathematics. Bifurcation theory is well-developed; the discipline is bringing it out of academic dynamical-systems work and into routine operational decision-making.
- It is not claiming that bifurcation intelligence replaces sensitivity analysis. The realistic deployment uses sensitivity analysis first (cheaply locate the parameters that matter), then bifurcation intelligence on the top few (find the regimes those parameters define).

## Realistic deployment

In Prismatic, the pattern is:

1. **Sensitivity sweep** over all candidate decision parameters identifies the 3-5 that move the output meaningfully.
2. **Bifurcation sweep** over those 3-5 produces a phase diagram with the operational regime boundaries.
3. **Early-warning monitors** are placed near the boundaries, watching for rising variance or autocorrelation in real operational data.
4. **The phase diagram** is the operator's primary cockpit display for that decision class; the [Nabla Infinity](@/glossary/nabla-infinity.md) framework attaches confidence to the boundary location.

This pattern is implemented across `apps/prismatic_dynamics/` (bifurcation detection), `apps/prismatic_monte_carlo/` (ensembles), and `apps/prismatic_visualisation/` (phase diagrams).

## Further reading

- Strogatz, *Nonlinear Dynamics and Chaos* (Westview, 2014).
- Saltelli et al., *Global Sensitivity Analysis: The Primer* (Wiley, 2008) — the canonical sensitivity-analysis text.
- Scheffer et al., *Early-warning signals for critical transitions*, Nature 461 (2009) 53-59 — the empirical-detection literature.
- [Bifurcation Intelligence concept page](@/concepts/bifurcation-intelligence.md) — full Prismatic-side definition.
