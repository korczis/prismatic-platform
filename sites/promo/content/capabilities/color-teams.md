+++
title = "Color Teams"
weight = 9
[extra]
icon = "eye"
color = "pink"
description = "Adversarial-defensive synthesis through 6 specialized security teams"
+++

## Overview

Color Teams implement epistemic security through adversarial-defensive synthesis. Six specialized teams work in coordination to ensure the platform's reasoning remains sound.

## The Six Teams

### Gray Team - Boundary Exploration

**Role**: Surface ambiguity without resolving it.

| Focus | Output |
|-------|--------|
| Specification gaps | Boundary reports |
| Edge cases | Stress scenarios |
| Affordance drift | Drift alerts |

### Red Team - Adversarial Simulation

**Role**: Simulate epistemic attacks.

| Technique | Purpose |
|-----------|---------|
| Truth distortion | Test belief resistance |
| Confidence manipulation | Verify thresholds |
| Signal poisoning | Test validation |
| Drift induction | Long-term stability |

### Blue Team - Epistemic Defense

**Role**: Defensive posture assessment.

| Function | Deliverable |
|----------|-------------|
| Signal aggregation | Evidence synthesis |
| Drift detection | Early warnings |
| Boundary monitoring | Perimeter status |

### Purple Team - Synthesis & Closure

**Role**: Close the Red-Blue loop.

| Authority | Action |
|-----------|--------|
| Closure determination | Red finding → Blue defense |
| Regression guarding | Prevent reopened gaps |
| False closure detection | Verify real fixes |

### White Team - Constructive Verification

**Role**: Prove systems hold.

| Method | Level |
|--------|-------|
| Contract validation | L1-L2 |
| Property testing | L3 |
| Formal proofs ([Lean4](@/glossary/lean4.md)) | L4-L5 |

### Black Team - Theoretical Threat Modeling

**Role**: Maximum isolation threat analysis.

| Constraint | Enforcement |
|------------|-------------|
| No executable output | ABSOLUTE |
| Abstract models only | ABSOLUTE |
| Isolated domain | MAXIMUM |

## Signal Flow

```
Gray (seeds) → Red (attacks) → Purple (synthesis)
                    ↑                  ↓
               Black (models)     Blue (defense)
                                       ↓
                                White (proofs)
```

## Commands

| Command | Purpose |
|---------|---------|
| `/color-team status` | All team status |
| `/red-team scenario` | Launch simulation |
| `/blue-team posture` | Defense assessment |
| `/purple-team closure` | Verify closures |
