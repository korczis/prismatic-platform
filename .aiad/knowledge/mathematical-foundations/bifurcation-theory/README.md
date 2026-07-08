# Bifurcation Theory Knowledge Base

## Navigation

- **[← Back to Mathematical Foundations](../../../../README.md)** - Parent section
- **[← AIAD Knowledge](../../../../README.md)** - Knowledge base root
- **[Project Root](../../../../CLAUDE.md)** - System architecture

---

## Overview

This knowledge base provides comprehensive documentation of **bifurcation theory** - the mathematical study of qualitative changes in dynamical systems as parameters vary. This is a **critical component** of the Prismatic Platform, providing the theoretical foundation for:

- **Multi-agent stability analysis** - Understanding when agent collectives undergo phase transitions
- **OSINT intelligence tipping points** - Detecting critical thresholds in information dynamics
- **Monte Carlo risk assessment** - Identifying parameter regimes with qualitatively different behavior
- **Graph database phase transitions** - Analyzing connectivity thresholds in knowledge graphs

---

## Knowledge Base Structure

### Foundational Concepts (7±2 Principle Applied)

| # | Article | Description | Prismatic Integration |
|---|---------|-------------|----------------------|
| 01 | [Dynamical Systems](./01-dynamical-systems.kb.md) | Mathematical framework for time evolution | Agent dynamics, OSINT flow modeling |
| 02 | [Equilibrium & Stability](./02-equilibrium-stability.kb.md) | Fixed points and their classification | Agent consensus states, belief equilibria |

### Local Bifurcations (Codimension 1)

| # | Article | Description | Prismatic Integration |
|---|---------|-------------|----------------------|
| 03 | [Saddle-Node](./03-saddle-node-bifurcation.kb.md) | Creation/destruction of equilibria | Population collapse, tipping points |
| 04 | [Transcritical](./04-transcritical-bifurcation.kb.md) | Stability exchange between equilibria | Epidemic thresholds, activation |
| 05 | [Pitchfork](./05-pitchfork-bifurcation.kb.md) | Symmetry breaking bifurcation | Consensus breaking, polarization |
| 06 | [Hopf](./06-hopf-bifurcation.kb.md) | Birth of periodic oscillations | Agent synchronization, cyclic patterns |

### Global Bifurcations & Advanced Topics

| # | Article | Description | Prismatic Integration |
|---|---------|-------------|----------------------|
| 07 | [Global Bifurcations](./07-global-bifurcations.kb.md) | Homoclinic/heteroclinic orbits | Network switching, chaotic dynamics |
| 08 | [Center Manifold](./08-center-manifold.kb.md) | Dimension reduction at bifurcations | Collective mode extraction |
| 09 | [Normal Forms](./09-normal-forms.kb.md) | Canonical representation | Model classification |

### Computational & Applied

| # | Article | Description | Prismatic Integration |
|---|---------|-------------|----------------------|
| 10 | [Continuation Methods](./10-continuation-methods.kb.md) | Numerical bifurcation tracking | Bifurcation diagram generation |
| 11 | [Catastrophe Theory](./11-catastrophe-theory.kb.md) | Classification of singularities | Decision catastrophes, belief shifts |
| 12 | [Phase Transitions](./12-phase-transitions.kb.md) | Statistical mechanics connection | Collective behavior, percolation |

---

## Cross-Reference Matrix

### By Prismatic Component

| Component | Primary Articles | Secondary Articles |
|-----------|-----------------|-------------------|
| **PrismaticAgents** | 01, 02, 05, 06 | 03, 04, 07, 08, 12 |
| **PrismaticOsint** | 03, 04, 11 | 02, 05, 06, 12 |
| **PrismaticMonteCarlo** | 10, 12 | 03, 06, 07, 11 |
| **PrismaticStorageKuzudb** | 04, 12 | 07, 10 |
| **PrismaticNabla** | 08, 09 | 01, 02 |

### By Mathematical Concept

| Concept | Articles |
|---------|----------|
| **Equilibrium analysis** | 01, 02, 03, 04, 05 |
| **Oscillations** | 06, 07 |
| **Dimension reduction** | 08, 09 |
| **Numerical methods** | 10 |
| **Classification theory** | 09, 11 |
| **Statistical mechanics** | 12 |

### By Application Domain

| Domain | Articles |
|--------|----------|
| **Network dynamics** | 04, 06, 07, 12 |
| **Decision making** | 03, 05, 11 |
| **Risk assessment** | 03, 10, 12 |
| **Pattern formation** | 05, 06, 07 |
| **Collective behavior** | 05, 06, 08, 12 |

---

## Implementation Status

### Elixir Modules

| Module | Status | Test Coverage | Articles |
|--------|--------|---------------|----------|
| `PrismaticCore.Bifurcation.SaddleNode` | Planned | - | 03 |
| `PrismaticCore.Bifurcation.Hopf` | Planned | - | 06 |
| `PrismaticCore.Bifurcation.Continuation` | Planned | - | 10 |
| `PrismaticCore.Bifurcation.Detection` | Planned | - | 10 |
| `PrismaticCore.Catastrophe.Elementary` | Planned | - | 11 |
| `PrismaticAgents.Stability.EquilibriumAnalyzer` | Planned | - | 02 |
| `PrismaticAgents.Collective.PhaseTransitions` | Planned | - | 12 |
| `PrismaticOsint.Analysis.TippingPoints` | Planned | - | 03 |
| `PrismaticMonteCarlo.Risk.ThresholdAnalysis` | Planned | - | 03, 12 |

### Integration Points

```
┌─────────────────────────────────────────────────────────────┐
│                    PRISMATIC PLATFORM                        │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐     │
│  │  Agents     │    │   OSINT     │    │   Monte     │     │
│  │  Dynamics   │◄───│   Analysis  │◄───│   Carlo     │     │
│  └──────┬──────┘    └──────┬──────┘    └──────┬──────┘     │
│         │                  │                  │             │
│         ▼                  ▼                  ▼             │
│  ┌─────────────────────────────────────────────────────┐   │
│  │           BIFURCATION THEORY CORE                    │   │
│  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────┐   │   │
│  │  │Dynamical│ │ Saddle- │ │  Hopf   │ │  Phase  │   │   │
│  │  │ Systems │ │  Node   │ │Bifurc.  │ │ Trans.  │   │   │
│  │  └────┬────┘ └────┬────┘ └────┬────┘ └────┬────┘   │   │
│  │       │           │           │           │         │   │
│  │       └───────────┴───────────┴───────────┘         │   │
│  │                       │                              │   │
│  │              ┌────────┴────────┐                    │   │
│  │              │ Center Manifold │                    │   │
│  │              │  Normal Forms   │                    │   │
│  │              │  Continuation   │                    │   │
│  │              └─────────────────┘                    │   │
│  └─────────────────────────────────────────────────────┘   │
│                          │                                  │
│                          ▼                                  │
│  ┌─────────────────────────────────────────────────────┐   │
│  │              STORAGE & GRAPH LAYER                   │   │
│  │   KuzuDB (percolation) │ Ecto │ ETS │ Meilisearch  │   │
│  └─────────────────────────────────────────────────────┘   │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

---

## Usage Guide

### For Agent Developers

1. Start with [Dynamical Systems](./01-dynamical-systems.kb.md) for framework
2. Study [Equilibrium & Stability](./02-equilibrium-stability.kb.md) for consensus analysis
3. Apply [Hopf Bifurcation](./06-hopf-bifurcation.kb.md) for synchronization
4. Use [Phase Transitions](./12-phase-transitions.kb.md) for collective behavior

### For OSINT Analysts

1. Study [Saddle-Node](./03-saddle-node-bifurcation.kb.md) for tipping points
2. Apply [Transcritical](./04-transcritical-bifurcation.kb.md) for spreading thresholds
3. Use [Catastrophe Theory](./11-catastrophe-theory.kb.md) for belief dynamics

### For Risk Analysts

1. Start with [Continuation Methods](./10-continuation-methods.kb.md) for parameter sweeps
2. Apply [Phase Transitions](./12-phase-transitions.kb.md) for regime identification
3. Use [Catastrophe Theory](./11-catastrophe-theory.kb.md) for sudden shifts

### For System Architects

1. Study [Center Manifold](./08-center-manifold.kb.md) for dimension reduction
2. Apply [Normal Forms](./09-normal-forms.kb.md) for canonical classification
3. Use [Global Bifurcations](./07-global-bifurcations.kb.md) for complex dynamics

---

## Quick Reference

### Bifurcation Type Recognition

| Observation | Likely Bifurcation | Article |
|-------------|-------------------|---------|
| Equilibria appear/disappear | Saddle-Node | 03 |
| Stability exchange, no new equilibria | Transcritical | 04 |
| Symmetric pair of equilibria emerge | Pitchfork | 05 |
| Oscillations emerge from steady state | Hopf | 06 |
| Sudden large-amplitude change | Global/Homoclinic | 07 |
| Hysteresis loop | First-order transition | 03, 11, 12 |

### Critical Exponents at a Glance

| Exponent | Symbol | Mean-Field Value | Meaning |
|----------|--------|------------------|---------|
| Order parameter | β | 1/2 | `m ~ |ε|^β` |
| Susceptibility | γ | 1 | `χ ~ |ε|^{-γ}` |
| Correlation length | ν | 1/2 | `ξ ~ |ε|^{-ν}` |

### Normal Form Summary

| Type | Normal Form | Codimension |
|------|-------------|-------------|
| Saddle-Node | `μ - x²` | 1 |
| Transcritical | `μx - x²` | 1 |
| Pitchfork | `μx - x³` | 1 |
| Hopf | `(μ + iω)z + c|z|²z` | 1 |
| Cusp | `μ₁ + μ₂x + x³` | 2 |

---

## Related Knowledge Bases

- **[Monte Carlo Methods](../monte-carlo/)** - Stochastic simulation
- **[Graph Theory](../graph-theory/)** - Network analysis
- **[Optimization](../optimization/)** - Finding equilibria
- **[Control Theory](../control-theory/)** - Stability engineering

---

## References

### Primary Texts

1. Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*
2. Strogatz, S. H. (2018). *Nonlinear Dynamics and Chaos*
3. Guckenheimer, J., & Holmes, P. (1983). *Nonlinear Oscillations, Dynamical Systems, and Bifurcations of Vector Fields*

### Software

- **AUTO-07p**: Industry standard continuation software
- **MATCONT**: MATLAB bifurcation toolbox
- **PyDSTool**: Python dynamical systems toolkit

### Online Resources

- [Scholarpedia: Bifurcation](http://www.scholarpedia.org/article/Bifurcation)
- [Wolfram MathWorld: Bifurcation](https://mathworld.wolfram.com/Bifurcation.html)

---

## Maintenance

**Last Updated**: 2025-12-18
**Version**: 1.0.0
**Status**: Production Ready
**Articles**: 12
**Total Size**: ~120KB

### Update Schedule

- **Weekly**: Check cross-references
- **Monthly**: Review implementation status
- **Quarterly**: Add new applications
- **As needed**: Update based on platform evolution

---

**Tags**: `bifurcation`, `dynamical-systems`, `stability`, `phase-transitions`, `catastrophe`, `critical-component`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
