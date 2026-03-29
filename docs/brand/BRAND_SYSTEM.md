# PRISMATIC BRAND SYSTEM v1.0

## Controlled Dark x Intelligence System

---

## DUAL-LAYER ARCHITECTURE

### Layer A: MYTH (SIG NIHL)

Tone: Cold. Sharp. Epistemic. Non-friendly.
Function: Philosophical backbone. Cultural differentiator.
Audience: Those who recognize what it means.

Rules:
- Never explain the myth. Let it resonate or pass.
- No over-dramatic language. Severity, not theater.
- Used in: taglines, philosophical anchors, footer marks, about page
- Font: Serif (editorial weight)

Example usage:
- "Powered by epistemic pressure."
- "SIG NIHL" mark in footer
- "Uncertainty is not the enemy. Guessing is."

### Layer B: SYSTEM (PRISMATIC)

Tone: Explicit. Concrete. Enterprise-readable.
Function: Commercial layer. What it does. Who pays. Why.
Audience: CISO, CRO, CFO, VP Procurement, PE partners.

Rules:
- Zero ambiguity
- Every claim demonstrable in UI or architecture
- No buzzwords (AI-powered, next-gen, revolutionary)
- Font: Sans-serif (system weight)

Example usage:
- "Traceable decision infrastructure for due diligence and risk intelligence."
- Module descriptions with measurable outcomes
- System diagrams mapping to real components

---

## HERO SECTION

### Headline
Decisions under uncertainty. Without guessing.

### Subheadline
Prismatic builds traceable, auditable decision systems
for due diligence, risk intelligence, and investigation workflows.

### Support line (myth layer)
Powered by epistemic pressure.

### Primary CTA
Request Assessment

### Secondary CTA
See the System

---

## 4 CORE USE-CASE MODULES

### 1. Due Diligence Engine

Investment and M&A due diligence with structured evidence,
competing hypotheses, and deterministic risk scoring.

- Evidence collection from 127+ OSINT sources with provenance tracking
- Multi-dimension scoring: legal, financial, integrity, evidence completeness
- Competing hypothesis evaluation with Bayesian posterior updating

Outcome: Auditable proceed/caution/halt recommendation with confidence score
and full evidence traceability in under 48 hours.

### 2. Risk Intelligence System

Continuous external risk monitoring with behavioral anomaly detection
and board-grade reporting.

- Structured scoring pipeline across 8 risk dimensions
- Statistical anomaly detection (KS-test baselines, drift monitoring)
- NIS2, DORA, ZKB compliance mapping with evidence chains

Outcome: Quantified risk scores updated continuously, with every score
traceable to source evidence. 60-80% faster than manual assessment.

### 3. OSINT Investigation Platform

Multi-source intelligence gathering with 127+ adapters,
entity resolution, and relationship graph analysis.

- Self-registering OSINT source adapters (Czech registries, EU sanctions, global sources)
- Entity resolution with graph-based relationship mapping
- Investigation session orchestration with real-time finding aggregation

Outcome: Comprehensive intelligence dossier with cross-referenced findings,
source attribution, and confidence-weighted evidence items.

### 4. Strategic Decision Layer

Epistemic decision infrastructure that separates evidence from opinion,
tracks outcomes, and calibrates over time.

- Explicit hypothesis competition with evidence linking
- Epistemic confidence derived from evidence quantity, quality, and consistency
- Outcome tracking with recommendation-vs-reality calibration

Outcome: Every decision traceable to evidence. Every recommendation
auditable. System accuracy measurable and improvable.

---

## VISUAL DESIGN SPEC

### Color Palette

Primary:
- Black: #000000 (backgrounds, primary surfaces)
- White: #ffffff (text, primary content)
- Signal Red: #ff2d2d (accent, alerts, critical states)

Secondary:
- Gray 900: #111111 (elevated surfaces, cards)
- Gray 600: #666666 (secondary text, borders)
- Gray 300: #cccccc (tertiary text, labels)

Functional (system layer only):
- Proceed Green: #22c55e (positive states, proceed verdicts)
- Caution Amber: #f59e0b (warning states, conditional verdicts)
- Halt Red: #ef4444 (negative states, halt verdicts)

### Typography

Myth Layer (SIG NIHL):
- Family: Georgia, "Times New Roman", serif
- Weight: 400 (normal), 700 (bold)
- Usage: Taglines, philosophical anchors, section epigraphs
- Style: Italic permitted for emphasis

System Layer (PRISMATIC):
- Family: Inter, system-ui, sans-serif
- Weight: 400 (body), 500 (medium), 700 (bold)
- Usage: Headlines, body text, UI elements, metrics
- Monospace: "JetBrains Mono", monospace (code, scores, data)

### Layout Rules

- No gradients
- No decorative noise
- No rounded corners > 4px on primary surfaces
- No drop shadows (use border separation only)
- Large spacing (minimum 2rem between sections)
- Maximum content width: 1200px
- Border style: 1px solid rgba(255,255,255,0.1)

### Component Patterns

Cards:
- Background: #111111
- Border: 1px solid rgba(255,255,255,0.08)
- Padding: 2rem
- Border-radius: 2px

Badges:
- Background: transparent
- Border: 1px solid currentColor
- Padding: 0.25rem 0.75rem
- Font: uppercase, letter-spacing 0.1em, 0.75rem
- Colors: white (default), red (critical), green (positive)

Buttons (primary):
- Background: #ffffff
- Text: #000000
- Padding: 0.75rem 2rem
- Border-radius: 0
- Font: 500 weight, uppercase, letter-spacing 0.05em

Buttons (secondary):
- Background: transparent
- Border: 1px solid #ffffff
- Text: #ffffff
- Same padding/radius as primary

---

## SYSTEM DIAGRAM

```
INPUT              CONTEXT           AGENTS            ORCHESTRATION
+-----------+     +------------+    +-------------+   +---------------+
| Case      |---->| Entity     |--->| OSINT       |-->| Session       |
| Evidence  |     | Resolution |    | Adapters    |   | Coordinator   |
| Target    |     | Graph      |    | (127+)      |   | Pipeline      |
+-----------+     +------------+    +-------------+   +---------------+
                                                            |
                                                            v
VALIDATION         DECISION          AUDIT            CALIBRATION
+-----------+     +------------+    +-------------+   +---------------+
| Epistemic |---->| Scoring    |--->| Evidence    |-->| Outcome       |
| Confidence|     | Engine     |    | Chain       |   | Tracking      |
| Nabla     |     | Hypothesis |    | Provenance  |   | Recalibration |
+-----------+     +------------+    +-------------+   +---------------+
```

Component mapping:
- INPUT: PrismaticDd.DecisionEngine.create_case/1, add_evidence/2
- CONTEXT: PrismaticDd.Entity.Store, PrismaticDd.Graph.Store
- AGENTS: PrismaticOsintSources (127+ self-registering adapters)
- ORCHESTRATION: PrismaticDd.Session, PrismaticDd.Scheduler
- VALIDATION: PrismaticNabla.Confidence, PrismaticDd.Decision.ScoringEngine
- DECISION: PrismaticDd.Decision.RecommendationEngine, HypothesisEngine
- AUDIT: EvidenceItem provenance, ScoreCard versioning, FindingRecord
- CALIBRATION: OutcomeRecord, calibration_summary/0

---

## LANGUAGE TRANSFORMATION RULES

### REMOVE
- "AI-powered" / "AI-driven" / "next-gen"
- "Unlock insights" / "Harness the power"
- Abstract metaphors without system grounding
- Vague philosophical density that obscures function

### KEEP
- Intellectual sharpness
- Anti-hype positioning
- Epistemic rigor language
- "Traceable" / "auditable" / "deterministic"

### ADD
- Operational clarity: what the system does, concretely
- Financial relevance: why someone pays for this
- Measurable outcomes: numbers, not adjectives
- System-level thinking: components, pipelines, not magic

---

## BEFORE / AFTER

### Before:
"Turn external exposure into auditable risk scores your board can act on."
"Prismatic is a structured scoring engine that quantifies cyber risk from
external signals, detects behavioral anomalies in supplier ecosystems,
and produces audit-ready evidence for NIS2, ZKB, and SOC 2 compliance."

Problems:
- Positions as security rating tool (too narrow)
- Hides the decision infrastructure
- "Board can act on" is vague
- No mention of due diligence, investigation, or decision support

### After:
"Decisions under uncertainty. Without guessing."
"Prismatic builds traceable, auditable decision systems for due diligence,
risk intelligence, and investigation workflows."

Improvements:
- Positions as decision infrastructure (correct framing)
- Covers all four use cases in one line
- "Traceable, auditable" = enterprise trust keywords
- "Without guessing" = anti-hype, epistemic positioning
- Half the words. Twice the clarity.

---

## SUCCESS METRICS

- CTO comprehension: 30 seconds to understand the system
- CFO comprehension: 60 seconds to understand payment rationale
- Myth layer: Feels dangerous and unique, not corporate
- System layer: Undeniable and concrete, not aspirational

---

*SIG NIHL*
*Uncertainty is not the enemy. Guessing is.*
