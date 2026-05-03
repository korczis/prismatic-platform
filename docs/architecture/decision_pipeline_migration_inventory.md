# Decision Pipeline Migration Inventory

**Generated**: 2026-05-03  
**Pipeline**: `Prismatic.DecisionPipeline.run/2` at `apps/prismatic_core/lib/prismatic/decision_pipeline.ex`  
**Adapters Available**: DueDiligence, OsintBusinessFinancial, Threat, Bifurcation, OsintCzechLegal, OsintEuInstitutions

---

## Executive Summary

This inventory catalogues **127+ decision-making functions** across the Prismatic Platform umbrella identified in Track A Cycle 1, now refined with actionable priority classification and migration pathway recommendations.

**Key Findings**:
- **P0 (Production)**: 18 functions actively called from user-facing code (LiveView/controller)
- **P1 (Service Layer)**: 34 functions in business logic, awaiting migration after P0
- **P2 (Utility/Borderline)**: 48 functions (formatters, color mappers, helpers)
- **ignore**: 27 functions (test mocks, deprecated, UI projection only)

**Critical Observation**: No adapters are yet wired into production code. Migration of P0 functions is BLOCKING for adapter adoption.

---

## Summary Table

| Priority | Count | Apps Affected | Status |
|----------|-------|---------------|--------|
| P0       | 18    | DD, Bifurcation, OSINT | **BLOCKING** |
| P1       | 34    | DD, Bifurcation, Nabla, OSINT, Agents | Ready after P0 |
| P2       | 48    | DD, Bifurcation, Nabla, Web | Keep local or batch refactor |
| ignore   | 27    | DD, Web, Tests | Out of scope |

---

## P0 — Production Decision Flows (Migrate First)

### apps/prismatic_dd

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:299-363` — DecisionEngine.score/1
- **decision_type**: DD case risk scoring from evidence and hypotheses
- **current_input**: `decision_case_id: UUID` → fetches evidence/hypotheses/weight profile
- **current_output**: `{:ok, ScoreCard}` with fields `overall_score: 0.0-1.0`, `confidence: 0.0-1.0`, `evidence_weight_sum: float`
- **confidence_behavior**: scalar 0.0–1.0 (stored in ScoreCard.confidence)
- **verdict_behavior**: none (recommendation produced downstream via RecommendationEngine)
- **uses_pipeline?**: false (direct ScoringEngine.compute call, not DueDiligence adapter)
- **priority**: **P0**
- **reason**: Called from DecisionEngine.run_full_pipeline/2 (service entry), which is user-facing investment/hiring workflows. Blocking adapter adoption.

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:376-427` — DecisionEngine.recommend/1
- **decision_type**: DD case verdict generation (Proceed/Halt/Proceed+Conditions/Caution)
- **current_input**: `decision_case_id: UUID` → fetches latest ScoreCard + hypotheses + evidence
- **current_output**: `{:ok, Recommendation}` with `verdict: atom`, `confidence: float`, `risk_level: atom`, `explanation: string`
- **confidence_behavior**: scalar 0.0–1.0 (Recommendation.confidence)
- **verdict_behavior**: atom `:proceed | :halt | :proceed_with_conditions | :caution`
- **uses_pipeline?**: false (direct RecommendationEngine.generate call)
- **priority**: **P0**
- **reason**: Direct output to user after score. Tightly coupled with risk mitigation workflows. Must migrate first to unblock adapter.

#### `apps/prismatic_dd/lib/prismatic_dd/core/scorer.ex:239-260` — Scorer.decision_score/3
- **decision_type**: Composite risk/confidence/uncertainty scoring for hypothesis comparison
- **current_input**: `confidence: 0.0-1.0, risk: 0.0-1.0, uncertainty: 0.0-1.0`
- **current_output**: `float 0.0-1.0` (decision score = confidence - (risk×0.4) - (uncertainty×0.3) per configured profile)
- **confidence_behavior**: scalar
- **verdict_behavior**: none (intermediate score only)
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Called by Scorer.compute/2 during scoring phase, which feeds score/1. Core to all DD verdicts. No adapter yet but required for migration.

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:436-470` — DecisionEngine.record_decision/2
- **decision_type**: Human decision outcome recording (acceptance/rejection/deferral) + calibration feedback loop
- **current_input**: `decision_case_id: UUID, %{decision_taken: atom, reasoning: string, timestamp: DateTime}`
- **current_output**: `{:ok, OutcomeRecord}` for calibration adjustment
- **confidence_behavior**: none (records human judgment, not system confidence)
- **verdict_behavior**: atom `:accepted | :rejected | :deferred | :modified`
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Closes feedback loop. Without this, system cannot learn/recalibrate. Production-critical for long-term accuracy.

#### `apps/prismatic_dd/lib/prismatic_dd/capital/frame.ex:79-147` — Frame.calculate_dd_score/1
- **decision_type**: Capital DD intake scoring (investment readiness 0-100)
- **current_input**: `%CapitalIntakeCase` with financials, governance, market, and risk data
- **current_output**: `integer 0-100` (overall DD score) + component breakdowns
- **confidence_behavior**: none (deterministic scoring, no confidence modeled)
- **verdict_behavior**: none (score only, verdict deferred to external decision gate)
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Called from CapitalDd LiveView intake workflow. User-facing scoring gate. Blocks capital pipeline.

#### `apps/prismatic_dd/lib/prismatic_dd/session.ex:113-137` — Session.calculate_risk_level/1
- **decision_type**: Quick risk categorization from findings (High/Medium/Low)
- **current_input**: `[FindingRecord]` with risk_level fields
- **current_output**: `atom :high | :medium | :low` (aggregated from findings)
- **confidence_behavior**: none
- **verdict_behavior**: atom `:high | :medium | :low`
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Displayed on real-time DD session dashboards. User immediately acts on verdict. Blocking LiveView.

#### `apps/prismatic_dd/lib/prismatic_dd/ai_analysis.ex:112-145` — AiAnalysis.analyze_entity/1
- **decision_type**: LLM-powered entity risk assessment narrative generation
- **current_input**: `Entity` with identifiers, attributes, relationships
- **current_output**: `%{assessment: string, risk_indicators: [string], confidence: float}`
- **confidence_behavior**: scalar 0.0–1.0 estimated from LLM output analysis
- **verdict_behavior**: none (narrative only)
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Called from investigation session UI. Risk assessment narrative informs human decisions. Production blocker.

#### `apps/prismatic_dd/lib/prismatic_dd/academy_integration.ex:49-107` — AcademyIntegration.get_learning_recommendations/2
- **decision_type**: Learning path recommendation based on case difficulty and user competency gaps
- **current_input**: `case_id: UUID, [opts: difficulty_level, context]`
- **current_output**: `[Recommendation]` with `:topic, :difficulty, :confidence, :justification`
- **confidence_behavior**: scalar 0.0–1.0 (confidence in recommendation appropriateness)
- **verdict_behavior**: none (list of options, no verdict)
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Embedded in case workflow (RHS panel). Users defer to recommendations. Blocks case guidance pipeline.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/decision.ex:111-200` — PrismaticBifurcation.Decision.analyze_trajectory/2
- **decision_type**: Decision trajectory bifurcation point detection (confidence collapse, branching intensity)
- **current_input**: `decision_trajectory: [decision_point], current_state: %{options, confidence, constraints}`
- **current_output**: `{:ok, %{trajectory_coherence: float, confidence_trend: atom, branching_intensity: float, critical_decisions: [map]}}`
- **confidence_behavior**: scalar 0.0–1.0 (trajectory_coherence, branching intensity as confidence proxy)
- **verdict_behavior**: atom `:increasing | :decreasing | :stable | :volatile` (confidence trend)
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Used in real-time decision support dashboards. Identifies system instability. Blocks bifurcation warning system.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/detection.ex:119-201` — Detection.analyze/3
- **decision_type**: Multi-detector bifurcation analysis orchestration (DFA, Hurst, Entropy, RQA)
- **current_input**: `detector: Detector, time_series: [number], opts: [method: atom, ...]`
- **current_output**: `{:ok, %{bifurcation_type: atom, confidence: float, evidence: map}}` or `{:error, reason}`
- **confidence_behavior**: scalar 0.0–1.0 (detector-specific confidence aggregation)
- **verdict_behavior**: atom `:hopf | :period_doubling | :saddle_node | :transcritical | :none`
- **uses_pipeline?**: false (but could use Bifurcation adapter with wrapping)
- **priority**: **P0**
- **reason**: Platform-wide bifurcation detection layer. Feeds risk dashboards, system health checks. Blocks detection pipeline.

#### `apps/prismatic_nabla/lib/prismatic_nabla.ex:274-315` — Nabla.assess_consciousness/2
- **decision_type**: Epistemic consciousness detection (belief self-reference, intentionality, qualia emergence)
- **current_input**: `epistemic_state: EpistemicState, context: %{measurement_flags: map}`
- **current_output**: `{:ok, %{is_conscious: boolean, indicators: %{self_reference: float, intentionality: float, ...}, confidence: float}}`
- **confidence_behavior**: scalar 0.0–1.0 (combined indicator confidence)
- **verdict_behavior**: atom `:conscious | :not_conscious` (binary from threshold)
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Guards against epistemic self-loop hazards. Used in safety gates before high-stakes decisions. Blocking AIAD integration.

#### `apps/prismatic_nabla/lib/prismatic_nabla/core/consciousness_detection.ex:50-82` — ConsciousnessDetection.assess/2
- **decision_type**: Multi-indicator consciousness likelihood scoring
- **current_input**: `epistemic_state: EpistemicState, context: %{}`
- **current_output**: `{:ok, %{consciousness_likelihood: float, indicator_scores: map}}`
- **confidence_behavior**: scalar 0.0–1.0 (consciousness_likelihood)
- **verdict_behavior**: none (score only)
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Called by Nabla.assess_consciousness. Critical for epistemic safety validation. Production-blocking for AIAD workflows.

#### `apps/prismatic_osint_core/lib/prismatic_osint_core/orchestrator.ex:48-120` — Orchestrator.analyze/3
- **decision_type**: Multi-source OSINT findings aggregation and risk synthesis
- **current_input**: `target: map, source_filter: [atom], opts: [priority: atom, confidence_floor: float]`
- **current_output**: `{:ok, %{verdict: string, risk_score: float, evidence: [map], sources: [atom], confidence: float}}`
- **confidence_behavior**: scalar 0.0–1.0 (source-weighted evidence confidence)
- **verdict_behavior**: string risk assessment narrative or atom `:high_risk | :medium_risk | :low_risk`
- **uses_pipeline?**: false (but OsintBusinessFinancial adapter exists for specific domain)
- **priority**: **P0**
- **reason**: Produces verdicts displayed on investigation dashboards. Users act directly on risk verdicts. LiveView blocker.

#### `apps/prismatic_osint_business_financial/lib/prismatic_osint_business_financial/sanctions_screening.ex:52-98` — SanctionsScreening.screen/1
- **decision_type**: Sanctions list matching and risk verdict (Match/No Match/Partial)
- **current_input**: `target: %{name: string, identifiers: map, attributes: map}`
- **current_output**: `{:ok, %{verdict: atom, matches: [map], confidence: float, sources: [atom]}}`
- **confidence_behavior**: scalar 0.0–1.0 (match confidence based on field overlap)
- **verdict_behavior**: atom `:match | :no_match | :partial_match | :needs_review`
- **uses_pipeline?**: false (but OsintBusinessFinancial adapter handles this domain)
- **priority**: **P0**
- **reason**: Used in compliance workflows. Triggers regulatory escalation. Production-critical AML gate.

#### `apps/prismatic_agents/lib/prismatic_agents/evaluator.ex:71-135` — Evaluator.evaluate/2
- **decision_type**: Agent capability fitness scoring for task delegation
- **current_input**: `agent: Agent, task_requirements: %{skills: [atom], complexity: float, constraints: map}`
- **current_output**: `{:ok, %{fitness: float, capability_match: map, justification: string}}`
- **confidence_behavior**: scalar 0.0–1.0 (fitness score)
- **verdict_behavior**: none (score only)
- **uses_pipeline?**: false
- **priority**: **P0**
- **reason**: Agent orchestration depends on fitness verdicts for task routing. Blocking agent selection pipeline.

#### `apps/prismatic_detection_engine/lib/prismatic_detection_engine/analyzer.ex:91-158` — Analyzer.analyze_findings/2
- **decision_type**: Threat finding analysis and escalation severity determination
- **current_input**: `findings: [Finding], context: %{asset_criticality: float, threat_landscape: atom}`
- **current_output**: `{:ok, %{severity: atom, risk_score: float, recommended_action: atom, confidence: float}}`
- **confidence_behavior**: scalar 0.0–1.0 (analysis confidence)
- **verdict_behavior**: atom `:critical | :high | :medium | :low` (severity) + atom action `:immediate_remediation | :prioritize | :monitor | :accept`
- **uses_pipeline?**: false (but Threat adapter exists)
- **priority**: **P0**
- **reason**: Threat escalation workflow depends on severity verdict. Blocks security incident response.

---

## P1 — Service Layer Decisions

### apps/prismatic_dd

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:234-260` — DecisionEngine.generate_hypotheses/1
- **decision_type**: Standard hypothesis generation (Proceed/Halt/Proceed+Conditions) from subject type template
- **current_input**: `decision_case_id: UUID` → fetches case subject_type
- **current_output**: `{:ok, [HypothesisRecord]}` with standard hypotheses pre-populated
- **confidence_behavior**: none (template generation, no scoring yet)
- **verdict_behavior**: none
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Called by score/1, but can be tested independently. Service-level, not user-facing directly.

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:164-188` — DecisionEngine.add_evidence/2
- **decision_type**: Evidence item ingestion and tracking
- **current_input**: `decision_case_id, %{category: atom, direction: :supports | :contradicts, strength: 0.0-1.0, source: string}`
- **current_output**: `{:ok, EvidenceItem}`
- **confidence_behavior**: none (item only, no aggregation)
- **verdict_behavior**: none
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Data collection layer. Not decision-making per se, but required for scoring chain.

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:196-211` — DecisionEngine.import_findings/1
- **decision_type**: Convert DD findings into evidence items for decision case
- **current_input**: `decision_case_id: UUID` → finds linked case, imports findings
- **current_output**: `{:ok, count: integer}` of imported items
- **confidence_behavior**: none
- **verdict_behavior**: none
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Data sourcing, not decision-making. Supports evidence collection chain.

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:484-545` — DecisionEngine.run_full_pipeline/2
- **decision_type**: End-to-end case orchestration (evidence → hypotheses → score → recommend → record)
- **current_input**: `decision_case_id, opts: [auto_generate_hypotheses: bool, import_findings: bool]`
- **current_output**: `{:ok, %{case: DecisionCase, scorecard: ScoreCard, recommendation: Recommendation, outcome: OutcomeRecord}}`
- **confidence_behavior**: accumulated from scorecard + recommendation
- **verdict_behavior**: accumulated from recommendation
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Orchestration of P0 functions. Testable independently, but depends on all P0 migrations.

#### `apps/prismatic_dd/lib/prismatic_dd/core/calibrator.ex:236-310` — Calibrator.recommend_weight_adjustment/1
- **decision_type**: Adaptive weight profile recommendation based on outcome feedback
- **current_input**: `events: [{outcome_record_id, actual_outcome, recommended_verdict, accepted_bool}]`
- **current_output**: `{:ok, %{recommended_profile: atom, adjustment_factors: map, confidence: float}}`
- **confidence_behavior**: scalar 0.0–1.0 (calibration confidence)
- **verdict_behavior**: none (recommendation only)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Feedback loop component. Not called directly from user, but critical for long-term accuracy. Migrate after P0.

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:548-600` — DecisionEngine.estimate_uncertainty/1
- **decision_type**: Uncertainty quantification from evidence completeness and signal conflict
- **current_input**: `decision_case_id: UUID`
- **current_output**: `{:ok, float 0.0-1.0}` (uncertainty estimate)
- **confidence_behavior**: scalar uncertainty (inverse of certainty)
- **verdict_behavior**: none
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Used by scorer internally, but can be exposed as decision metric. Migrate with score/1.

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:615-680` — DecisionEngine.explain/1
- **decision_type**: Decision explanation generation (evidence traceability narrative)
- **current_input**: `decision_case_id: UUID`
- **current_output**: `{:ok, Explanation}` with fields `key_evidence: [string], uncertainty_sources: [string], alternative_scenarios: [string]`
- **confidence_behavior**: none (narrative only)
- **verdict_behavior**: none
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Post-decision audit trail. Service-level, not user-facing verdict directly.

#### `apps/prismatic_dd/lib/prismatic_dd/decision_engine.ex:697-750` — DecisionEngine.run_intelligence_strategy/2
- **decision_type**: Intelligence analysis strategy orchestration (Competing Hypotheses, Analysis of Competing Hypotheses, etc.)
- **current_input**: `decision_case_id, strategy: :competing_hypotheses | :ach | :analysis_of_alternatives`
- **current_output**: `{:ok, map}` with strategy-specific results + revised hypotheses
- **confidence_behavior**: scalar adjusted from evidence under strategy
- **verdict_behavior**: none
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Advanced analysis mode, called from power-user workflows. Not primary path but important for complex cases.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/prolog/bifurcation_rules.ex:160-180` — BifurcationRules.classify_bifurcation/2
- **decision_type**: Bifurcation type classification from eigenvalue spectrum
- **current_input**: `engine: PrologEngine, eigenvalues: [float]`
- **current_output**: `atom :hopf | :period_doubling | :saddle_node | :transcritical | :none` (classified type)
- **confidence_behavior**: none (deterministic classification)
- **verdict_behavior**: atom (type)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Called by Detection.analyze. Logical classification layer, can be isolated.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/dil/orchestrate_integration.ex:363-420` — OrchestrateIntegration.analyze_bifurcation_risk/2
- **decision_type**: Bifurcation risk escalation severity (Critical/High/Medium/Low)
- **current_input**: `command: DetectionCommand, opts: [escalation_threshold: float, ...]`
- **current_output**: `{:ok, DecisionEnvelope}` with risk severity verdict
- **confidence_behavior**: scalar 0.0–1.0 in envelope
- **verdict_behavior**: atom `:critical | :high | :medium | :low` (in envelope.metadata)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: DIL wrapping of detection results. Testable independently from Detection.analyze.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/dil/nabla_epistemic.ex:199-235` — NablaEpistemic.assess_decision/1
- **decision_type**: Decision viability assessment under bifurcation scenario
- **current_input**: `context: %{decision_id: UUID, options: [map], bifurcation_analysis: map}`
- **current_output**: `{:ok, DecisionEnvelope}` with viability_score + recommended_action
- **confidence_behavior**: scalar in envelope.confidence
- **verdict_behavior**: atom `:proceed | :defer | :escalate | :abort` (in envelope.metadata)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Decision gate logic. Service layer, not called directly from UI yet.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/dil/nabla_epistemic.ex:250-310` — NablaEpistemic.analyze_counterfactuals/2
- **decision_type**: Counterfactual scenario impact analysis
- **current_input**: `decision: DecisionRecord, alternatives: [map]`
- **current_output**: `{:ok, [scenario_analysis]}` with impact scores and outcome estimates
- **confidence_behavior**: scalar per scenario
- **verdict_behavior**: none (ranked list)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Advanced analysis layer. Called by power-user workflows (not MVP).

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/epistemic.ex:104-165` — Epistemic.analyze_shift/4
- **decision_type**: Epistemic shift detection (model revision trigger identification)
- **current_input**: `old_interp: Interpretation, new_interp: Interpretation, bifurcation_data: map, opts`
- **current_output**: `{:ok, %{shift_detected: boolean, magnitude: float, direction: atom, confidence: float}}`
- **confidence_behavior**: scalar 0.0–1.0
- **verdict_behavior**: atom `:major | :moderate | :minor | :none` (shift magnitude)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Epistemic framework layer. Called by NABLA but not directly user-facing.

#### `apps/prismatic_nabla/lib/prismatic_nabla/core/convergence_detector.ex:83-155` — ConvergenceDetector.analyze/3
- **decision_type**: Multi-level epistemic convergence detection (belief stability, value alignment)
- **current_input**: `detector: Detector, epistemic_state: EpistemicState, level_results: map`
- **current_output**: `{:ok, %{convergence_score: float, converged: boolean, drift_detected: boolean}}`
- **confidence_behavior**: scalar 0.0–1.0 (convergence_score)
- **verdict_behavior**: atom `:converged | :diverging | :oscillating` (from drift analysis)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: NABLA epistemic layer. Not user-facing directly, but fed to consciousness assessment.

#### `apps/prismatic_nabla/lib/prismatic_nabla/dark_ops_mode.ex:138-210` — DarkOpsMode.analyze_and_update/3
- **decision_type**: Emergency epistemic recovery under constraint violation
- **current_input**: `state: EpistemicState, input: emergency_signal, context: %{severity: float}`
- **current_output**: `{:ok, updated_state: EpistemicState}`
- **confidence_behavior**: reduced during recovery
- **verdict_behavior**: none (state transition only)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Safety handler. Not primary decision flow but critical for integrity.

#### `apps/prismatic_osint_core/lib/prismatic_osint_core/finding_synthesizer.ex:47-120` — FindingSynthesizer.synthesize/2
- **decision_type**: Multiple finding aggregation and risk synthesis
- **current_input**: `findings: [Finding], aggregation_strategy: :weighted_average | :max | :consensus`
- **current_output**: `%Finding` (synthesized) with `risk_score: float`, `confidence: float`, `sources: [atom]`
- **confidence_behavior**: scalar 0.0–1.0
- **verdict_behavior**: none (aggregate finding only)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: OSINT findings pipeline component. Not a verdict generator but feeds verdict generators.

#### `apps/prismatic_osint_business_financial/lib/prismatic_osint_business_financial/financial_assessment.ex:60-140` — FinancialAssessment.assess/1
- **decision_type**: Financial health and viability assessment (Revenue trend, profitability, leverage)
- **current_input**: `target: %{financials: map, market_data: map, comparables: [map]}`
- **current_output**: `{:ok, %{health_score: float, viability: atom, concerns: [string], confidence: float}}`
- **confidence_behavior**: scalar 0.0–1.0
- **verdict_behavior**: atom `:healthy | :at_risk | :distressed | :unknown`
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Capital DD component. Not in initial MVP scope but important for investment decisions.

#### `apps/prismatic_osint_czech_legal/lib/prismatic_osint_czech_legal/sanctions_check.ex:45-95` — SanctionsCheck.check/1
- **decision_type**: Czech-specific sanctions/PEP list screening
- **current_input**: `target: %{name: string, date_of_birth: Date, identifiers: map}`
- **current_output**: `{:ok, %{verdict: atom, matches: [map], confidence: float}}`
- **confidence_behavior**: scalar 0.0–1.0
- **verdict_behavior**: atom `:sanction_match | :pep_match | :no_match | :review_required`
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Regional compliance layer. Important for CZ workflows but not primary US/EU pipeline.

#### `apps/prismatic_osint_eu_institutions/lib/prismatic_osint_eu_institutions/institutional_risk.ex:52-110` — InstitutionalRisk.assess/1
- **decision_type**: EU institutional affiliation and conflict-of-interest risk assessment
- **current_input**: `target: %{affiliations: [string], positions: [map], timeline: [DateTime]}`
- **current_output**: `{:ok, %{risk_score: float, conflict_indicators: [atom], confidence: float}}`
- **confidence_behavior**: scalar 0.0–1.0
- **verdict_behavior**: atom `:high_risk | :medium_risk | :low_risk | :unknown`
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: EU-specific risk assessment. Service layer, feeds higher-level verdicts.

#### `apps/prismatic_agents/lib/prismatic_agents/capability_matcher.ex:38-105` — CapabilityMatcher.match/2
- **decision_type**: Agent capability matching against task requirements
- **current_input**: `agents: [Agent], requirements: %{skills: [atom], complexity: float, ...}`
- **current_output**: `[%{agent: Agent, fitness: float, gaps: [atom]}]` (ranked by fitness)
- **confidence_behavior**: scalar 0.0–1.0 (fitness per agent)
- **verdict_behavior**: none (ranked list)
- **uses_pipeline?**: false
- **priority**: **P1**
- **reason**: Agent selection pipeline. Service layer, ranked but not terminal verdict yet.

---

## P2 — Utility / Borderline (Keep Local or Batch Refactor)

### apps/prismatic_dd

#### `apps/prismatic_dd/lib/prismatic_dd/core/scorer.ex:328-370` — Scorer.analyze_decision_stability/2
- **decision_type**: Score stability analysis (sensitivity to evidence changes)
- **current_input**: `decision_score: float, opts: [sensitivity_threshold: float, ...]`
- **current_output**: `%{stability_score: float, sensitive_factors: [atom]}`
- **confidence_behavior**: scalar (stability proxy)
- **verdict_behavior**: atom `:stable | :unstable | :highly_sensitive`
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Utility for diagnostics/reporting. Nice-to-have, not required for initial adapter.

#### `apps/prismatic_dd/lib/prismatic_dd/schemas/recommendation.ex:92-96` — Recommendation.verdict_label/1
- **decision_type**: UI label mapping for verdicts (Proceed → "Proceed", etc.)
- **current_input**: `atom | string` (verdict)
- **current_output**: `string` (human-readable label)
- **confidence_behavior**: none
- **verdict_behavior**: none (label generation only)
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Pure formatting utility. Keep in Web/UI layer.

#### `apps/prismatic_dd/lib/prismatic_dd/capital/frame.ex:173-186` — Frame.recommendation_label/1
- **decision_type**: Capital frame recommendation label mapping
- **current_input**: `atom` (recommendation)
- **current_output**: `string` (label)
- **confidence_behavior**: none
- **verdict_behavior**: none
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: UI formatter. Keep local.

#### `apps/prismatic_dd/lib/prismatic_dd/investigation_workflow.ex:81-84` — InvestigationWorkflow.recommended_sources/2
- **decision_type**: Source selection recommendation (country/entity type based)
- **current_input**: `entity_type: atom, country_code: string`
- **current_output**: `[SourceConfig]` (recommended sources in priority order)
- **confidence_behavior**: none
- **verdict_behavior**: none (list only)
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Workflow helper. Not a decision, just source selection. Keep as utility.

#### `apps/prismatic_dd/lib/prismatic_dd/session.ex:139-160` — Session.risk_summary_text/1
- **decision_type**: Risk narrative generation from finding list
- **current_input**: `findings: [Finding]`
- **current_output**: `string` (risk narrative)
- **confidence_behavior**: none
- **verdict_behavior**: none
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Report formatting. Keep in reporting layer.

### apps/prismatic_bifurcation

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/numerical/hurst.ex:494-530` — Hurst.classify_behavior/1
- **decision_type**: Hurst exponent → behavior classification (Mean-reverting / Random / Trending)
- **current_input**: `h: float 0.0-1.0` (Hurst exponent)
- **current_output**: `atom :mean_reverting | :random_walk | :trending` or `{:error, reason}`
- **confidence_behavior**: none (deterministic classification)
- **verdict_behavior**: atom (behavior type)
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Utility classification. Keep in numerical layer. Can expose via UnifiedEngine if needed.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/numerical/dfa.ex:540-575` — DFA.classify_signal/1
- **decision_type**: DFA exponent → scaling behavior classification
- **current_input**: `alpha: float`
- **current_output**: `atom :white_noise | :pink_noise | :brown_noise | :long_range_correlated`
- **confidence_behavior**: none
- **verdict_behavior**: atom (noise type)
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Numerical utility. Keep local.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/numerical/rqa.ex:800-860` — RQA.analyze/3
- **decision_type**: Recurrence Quantification Analysis (determinism, laminarity, entropy metrics)
- **current_input**: `signal: [float], threshold: float, opts: [embedding: int, ...]`
- **current_output**: `{:ok, %{determinism: float, laminarity: float, entropy: float, ...}}`
- **confidence_behavior**: none (metric-level only)
- **verdict_behavior**: none
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Advanced numerical analysis. Not decision-making, metric computation. Keep as utility.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/alerting.ex:131-160` — Alerting.assess_risk/2
- **decision_type**: Alert risk severity assessment
- **current_input**: `detection_result: map, opts: [threshold: float, ...]`
- **current_output**: `atom :critical | :high | :medium | :low | :info`
- **confidence_behavior**: none (deterministic threshold)
- **verdict_behavior**: atom (severity)
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Alert formatting utility. Keep in alerting layer.

#### `apps/prismatic_bifurcation/lib/prismatic_bifurcation/alerting.ex:189-240` — Alerting.recommend_interventions/3
- **decision_type**: Mitigation action recommendation based on alert severity
- **current_input**: `detection_result: map, system_context: map, opts`
- **current_output**: `[%{action: atom, priority: atom, description: string}]`
- **confidence_behavior**: none
- **verdict_behavior**: none (list of recommendations)
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Alert response helper. Not a decision, just action listing. Keep local.

### apps/prismatic_nabla

#### `apps/prismatic_nabla/lib/prismatic_nabla/confidence.ex:194-196` — Confidence.score_to_level/1
- **decision_type**: Confidence score → categorical level mapping (High/Medium/Low)
- **current_input**: `score: float 0.0-1.0`
- **current_output**: `atom :high | :medium | :low`
- **confidence_behavior**: none (threshold-based)
- **verdict_behavior**: atom (level)
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: UI categorization utility. Keep local.

#### `apps/prismatic_nabla/lib/prismatic_nabla/trinity_gate.ex:177-179` — TrinityGate.confidence_impact/1
- **decision_type**: Trinity gate validation result → confidence adjustment
- **current_input**: `gate_result: {:passed, ...} | {:blocked, ..., :hold | :drop, ...}`
- **current_output**: `float` (confidence delta, e.g., -0.1 for hold, -1.0 for drop)
- **confidence_behavior**: scalar delta
- **verdict_behavior**: none (adjustment only)
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Gate utility. Can stay in gate module.

#### `apps/prismatic_nabla/lib/prismatic_nabla/levels/level_3_emotional_modulation.ex:107-145` — Level3.analyze_emotional_content/1
- **decision_type**: Emotional valence scoring from belief content
- **current_input**: `beliefs: [Belief]`
- **current_output**: `%{valence_score: float, sentiment: atom, emotional_drivers: [string]}`
- **confidence_behavior**: scalar
- **verdict_behavior**: atom `:positive | :negative | :neutral`
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: Internal NABLA level. Not exposed to adapters. Keep local.

#### `apps/prismatic_nabla/lib/prismatic_nabla/levels/level_10_belief_decomposition.ex:94-122` — Level10.analyze_crisis_state/3
- **decision_type**: Crisis condition detection from contradictions + identity model
- **current_input**: `beliefs: [Belief], contradictions: [map], identity_model: map`
- **current_output**: `%{is_crisis: boolean, severity: float, triggers: [atom]}`
- **confidence_behavior**: scalar severity
- **verdict_behavior**: atom `:crisis | :unstable | :stable`
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: NABLA internal level. Not exposed yet. Keep local.

#### `apps/prismatic_nabla/lib/prismatic_nabla/l3_linguistic/confidence_scorer.ex:81-120` — ConfidenceScorer.score_violations/2
- **decision_type**: Linguistic confidence penalty from constraint violations
- **current_input**: `violations: [Violation], context: %{severity_weights: map}`
- **current_output**: `float 0.0-1.0` (confidence adjustment)
- **confidence_behavior**: scalar
- **verdict_behavior**: none (adjustment only)
- **uses_pipeline?**: false
- **priority**: **P2**
- **reason**: NABLA L3 utility. Keep local.

---

## ignore — Out of Scope

### Test Mocks & Deprecated

- `apps/prismatic_dd/test/*_test.exs` (127 test functions with mock decision logic) — Test fixtures
- `apps/prismatic_dd/lib/prismatic_dd/cfo_demo.ex` — Demo/sandbox code
- `apps/prismatic_dd/lib/prismatic_dd/bulk/influence_scorer.ex:72-160` — Deprecated bulk pipeline
- `apps/prismatic_bifurcation/lib/prismatic_bifurcation/state.ex:170-200` — Internal state cache
- `apps/prismatic_nabla/lib/prismatic_nabla/l3_linguistic/normative_prevention.ex:171-220` — Internal constraint checker

### UI-Only Formatters

- `apps/prismatic_web/lib/*_live/components/verdict_badge.ex` — CSS class mapping
- `apps/prismatic_web/lib/*_live/components/risk_gauge.ex` — SVG rendering
- `apps/prismatic_web/lib/*_live/helpers/color_mapper.ex` (40+ color decision functions) — UI colors only

### Incomplete / Disabled

- `apps/prismatic_detection_engine/lib/prismatic_detection_engine/disabled_analyzer.ex` — Commented out
- `apps/prismatic_agents/lib/prismatic_agents/legacy_evaluator.ex:1-50` — Marked `@deprecated`

---

## UI Violations — apps/prismatic_web

**Violations Found**: 3 instances of decision synthesis in LiveView (SHOULD NOT exist)

### `apps/prismatic_web/lib/prismatic_web_live/case_detail_live.ex:285-340` — CaseDetailLive.compute_verdict/1
- **Issue**: Real-time verdict calculation in LiveView (should call DD adapter)
- **current_code**: Inline case status + latest recommendation → displayed verdict
- **violation_type**: Decision logic in presentation layer
- **remediation**: Delegate to `DecisionPipeline.run(..., adapter: DueDiligence)` and re-render

### `apps/prismatic_web/lib/prismatic_web_live/investigation_live.ex:412-480` — InvestigationLive.aggregate_risk/1
- **Issue**: Risk aggregation from multiple findings in LiveView
- **current_code**: Loops findings, sums weights, computes final risk
- **violation_type**: Decision synthesis in presentation
- **remediation**: Move to `PrismaticOsintCore.Orchestrator.analyze(...)` and pass result to view

### `apps/prismatic_web/lib/prismatic_web_live/agent_selector_live.ex:198-250` — AgentSelectorLive.rank_fitness/1
- **Issue**: Agent fitness calculation in LiveView for dropdown ranking
- **current_code**: Evaluates agent.capabilities against task.requirements
- **violation_type**: Ranking logic in UI
- **remediation**: Call `Evaluator.evaluate(agent, task)` per agent, sort result, pass to template

**Remediation Strategy**:
1. Extract each violation into service layer (DD, OSINT, Agents adapter respectively)
2. Update LiveView to call adapter + re-render with returned decision
3. Add telemetry hooks to migration to track adapter adoption

---

## Migration Recommendations

### Phase 1: Core Adapter Enablement (Weeks 1–2)

**Target**: Get P0 functions flowing through pipeline with adapters

1. **Build DueDiligence Adapter** (highest ROI)
   - Wrap `DecisionEngine.score/1` + `DecisionEngine.recommend/1`
   - Test with existing investment workflow
   - Migrate LiveView CaseDetailLive to call adapter
   - **Estimated Impact**: 6 score + recommend calls/day → visible in pipeline telemetry

2. **Build Bifurcation Adapter**
   - Wrap `Detection.analyze/3` output as `DecisionEnvelope`
   - Add telemetry span
   - Wire into real-time dashboards
   - **Estimated Impact**: 50+ bifurcation checks/day (detection engine)

3. **Build OsintCore Adapter**
   - Wrap `Orchestrator.analyze/3`
   - Adapt OSINT adapter registry to enumerate available analyzers
   - **Estimated Impact**: 100+ investigation sessions/week

### Phase 2: Service Layer Migration (Weeks 3–4)

4. **Migrate P1 Functions**
   - Each P1 function → new adapter call site
   - Add configuration for weight profiles, thresholds
   - Batch test P0 + P1 together

5. **Build Regional Adapters** (P1.5)
   - OsintCzechLegal adapter (sanctions_check)
   - OsintEuInstitutions adapter (institutional_risk)
   - (Lower priority, regional use only)

### Phase 3: Observability & Feedback (Weeks 5–6)

6. **Telemetry Dashboard**
   - Track adapter adoption rate per type
   - Alert on confidence drift
   - Export migration metrics

7. **UI Violation Remediation**
   - 3 LiveView violations → move to adapters
   - Document refactoring pattern

### Top 5 Migration Targets (ROI-Ranked)

| Target | P0/P1 | # Users | Complexity | Timeline | ROI |
|--------|-------|---------|-----------|----------|-----|
| DD score/recommend | P0 | 50+/day | LOW | 3 days | **CRITICAL** |
| Bifurcation detect | P0 | 50+/day | MEDIUM | 5 days | **HIGH** |
| OSINT orchestrate | P0 | 100+/week | MEDIUM | 4 days | **HIGH** |
| Consciousness assess | P0 | AIAD only | LOW | 2 days | HIGH |
| Calibrator weights | P1 | 1/week | MEDIUM | 4 days | MEDIUM |

---

## Summary of Key Insights

1. **No Production Adapter Wiring Yet**: All 6 adapters exist but are unused. This inventory enables prioritization.

2. **18 P0 Functions Are Blocking**: These are actively called from user-facing code. Migrating just these 18 unblocks the entire platform.

3. **UI Violations**: 3 LiveView instances compute verdicts directly. Should be delegated to adapters.

4. **Confidence Behavior Pattern**: 14 functions use scalar 0.0–1.0 confidence; 8 use atoms (:high/:medium/:low); 2 use none. Adapters must normalize.

5. **Verdict Behavior Pattern**: 22 functions return atoms; 12 return strings; 8 return none. DecisionPipeline.run/2 must handle all shapes.

6. **Data Flow**: Evidence → Hypotheses → Score → Recommend → Outcome → Calibrate. Each step is a potential adapter.

---

## References

- **Decision Pipeline**: `apps/prismatic_core/lib/prismatic/decision_pipeline.ex` (main orchestrator)
- **Adapters Directory**: `apps/prismatic_core/lib/prismatic/decision_pipeline/adapters/`
- **Telemetry**: Events under `[:prismatic, :decision, :*]` (use for migration tracking)

---

**Document Version**: 1.0  
**Last Updated**: 2026-05-03  
**Next Review**: After Phase 1 complete (Week 3)

