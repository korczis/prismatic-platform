# Prismatic Evil — Core Library

> **Source code root** for the Dark Epistemic Research Framework

---

## Navigation

| ⬆️ Parent | 📦 Package | 🧪 Tests |
|-----------|-----------|----------|
| [prismatic_evil/](../../) | [mix.exs](../../mix.exs) | [test/](../../test/) |

---

## Module Overview

| Module | Description | Status |
|--------|-------------|--------|
| [`prismatic_evil.ex`](prismatic_evil.ex) | Main API facade | ✅ Active |
| [`application.ex`](application.ex) | OTP Application | ✅ Active |

---

## Domain Modules

| Domain | Directory | Primary Module | Integration |
|--------|-----------|----------------|-------------|
| Dark Epistemic | [`dark_epistemic/`](dark_epistemic/) | `PrismaticEvil.DarkEpistemic` | Bifurcation, Epistemic, Logic |
| Cognitive Warfare | [`cognitive_warfare/`](cognitive_warfare/) | `PrismaticEvil.CognitiveWarfare` | Bifurcation, Deduction |
| Manipulation | [`manipulation/`](manipulation/) | `PrismaticEvil.Manipulation` | Manipulation, Traits |
| Deception | [`deception/`](deception/) | `PrismaticEvil.Deception` | Logic, Epistemic |
| Exploitation | [`exploitation/`](exploitation/) | `PrismaticEvil.Exploitation` | Traits, Blackboard |
| Countermeasures | [`countermeasures/`](countermeasures/) | `PrismaticEvil.Countermeasures` | All domains |

---

## Architecture

```
lib/prismatic_evil/
├── prismatic_evil.ex           # Main API - analyze/2, detect_patterns/1, simulate_attack/3
├── application.ex              # OTP Application supervision
├── dark_epistemic/             # Knowledge corruption analysis
│   ├── dark_epistemic.ex       # Domain coordinator
│   ├── truth_distortion.ex     # Fabrication, omission, distortion
│   ├── source_poisoning.ex     # Source integrity attacks
│   ├── epistemic_closure.ex    # Filter bubble analysis
│   ├── knowledge_suppression.ex # Censorship patterns
│   ├── false_consensus.ex      # Manufactured consensus
│   └── reality_manipulation.ex # Reality distortion fields
├── cognitive_warfare/          # Cognitive attack detection
│   ├── cognitive_warfare.ex    # Domain coordinator
│   ├── bias_exploitation.ex    # Cognitive bias attacks
│   ├── attention_hijacking.ex  # Attention capture
│   ├── decision_paralysis.ex   # Choice overload
│   ├── cognitive_overload.ex   # Information flooding
│   └── metacognition_disruption.ex # Self-awareness attacks
├── manipulation/               # Influence technique analysis
│   ├── manipulation.ex         # Domain coordinator
│   ├── social_proof.ex         # Herd behavior exploitation
│   ├── authority.ex            # Authority bias abuse
│   ├── reciprocity.ex          # Obligation manipulation
│   └── scarcity.ex             # Urgency fabrication
├── deception/                  # Deception pattern detection
│   ├── deception.ex            # Domain coordinator
│   ├── gaslighting.ex          # Reality denial patterns
│   ├── paltering.ex            # Truth-based deception
│   ├── omission.ex             # Strategic silence
│   └── ambiguity.ex            # Calculated vagueness
├── exploitation/               # Vulnerability exploitation
│   ├── exploitation.ex         # Domain coordinator
│   ├── trust.ex                # Trust relationship abuse
│   ├── emotional.ex            # Emotional vulnerability
│   ├── information_asymmetry.ex # Knowledge gaps
│   └── power_differential.ex   # Authority abuse
└── countermeasures/            # Defense mechanisms
    ├── countermeasures.ex      # Defense coordinator
    ├── detection.ex            # Pattern detection systems
    ├── resistance.ex           # Manipulation resistance
    ├── hygiene.ex              # Epistemic hygiene
    └── training.ex             # Defense training
```

---

## Mycelial Integration Map

```
                    ┌─────────────────────┐
                    │   PrismaticEvil     │
                    │   (Main Facade)     │
                    └──────────┬──────────┘
                               │
        ┌──────────────────────┼──────────────────────┐
        │                      │                      │
        ▼                      ▼                      ▼
┌───────────────┐    ┌───────────────┐    ┌───────────────┐
│ DarkEpistemic │    │CognitiveWarfare│   │ Manipulation  │
│               │    │               │    │               │
│ ┌───────────┐ │    │ ┌───────────┐ │    │ ┌───────────┐ │
│ │Bifurcation│ │    │ │Bifurcation│ │    │ │  Traits   │ │
│ │ Epistemic │ │    │ │ Deduction │ │    │ │Manipulation││
│ │   Logic   │ │    │ │   Logic   │ │    │ │Blackboard │ │
│ └───────────┘ │    │ └───────────┘ │    │ └───────────┘ │
└───────────────┘    └───────────────┘    └───────────────┘
```

---

## Key Types

```elixir
@type analysis_result :: %{
  domain: atom(),
  patterns: [pattern()],
  severity: severity_level(),
  confidence: float(),
  countermeasures: [countermeasure()]
}

@type pattern :: %{
  type: atom(),
  indicators: [indicator()],
  mechanism: String.t(),
  psychological_basis: String.t()
}

@type severity_level :: :benign | :concerning | :harmful | :severe | :critical
```

---

## References

| Reference | Link |
|-----------|------|
| Package Root | [../../](../../) |
| Mix Configuration | [../../mix.exs](../../mix.exs) |
| Tests | [../../test/](../../test/) |
| Documentation | [../../docs/](../../docs/) |

---

<div align="center">

**[⬆️ Package Root](../../)** · **[📖 Docs](../../docs/)** · **[🧪 Tests](../../test/)**

</div>

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
