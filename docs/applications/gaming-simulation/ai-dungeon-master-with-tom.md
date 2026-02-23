+++
title = "AI Dungeon master with ToM"
description = "AI Dungeon master with ToM — A Prismatic-native application within the 'Gaming & Simulation' domain, combining agent societies, blackboard coordination, and replayable decisions."
date = 2025-09-08
weight = 9

[taxonomies]
tags = ["application", "use-case", "gaming", "ai"]
categories = ["applications", "gaming-simulation"]
audience = ["business", "developers", "researchers", "medical"]
difficulty = ["intermediate", "advanced"]
content_type = ["use-case"]
language = ["english"]
status = ["draft"]

[extra]
toc = true
github_edit = true
featured_application = false
demo_available = false
+++

# Narrative Generation Engine with Theory of Mind

> **Category:** Computational Narrative & Interactive Storytelling Research
> **Purpose:** Theoretical framework for studying automated narrative generation and interactive storytelling systems with theory of mind capabilities. Designed for academic research into computational creativity, narrative psychology, and human-AI collaborative storytelling.

⚠️ **ACADEMIC RESEARCH DISCLAIMER**: This is a theoretical narrative generation research framework designed for academic study of computational creativity and interactive storytelling mechanisms. NOT intended for commercial gaming applications, entertainment product development, or automated content generation services. No guarantees of narrative quality, engagement effectiveness, or storytelling outcomes.

---

## 🎯 Research Overview

This computational creativity research application investigates **automated narrative generation with theory of mind integration** through natural language processing, cognitive modeling, and interactive storytelling methodologies. The framework explores how artificial systems can generate contextually appropriate narratives while maintaining awareness of reader/player mental states and preferences.

### Primary Research Objectives
- Study computational models for context-aware narrative generation and adaptation
- Investigate theory of mind integration in interactive storytelling systems
- Analyze personalization mechanisms for narrative content based on reader cognitive models
- Research collaborative human-AI storytelling dynamics and creative partnership patterns

### Key Research Questions
1. **Narrative Coherence**: How can automated systems maintain narrative consistency across extended interactive stories?
2. **Theory of Mind Integration**: How can narrative generators model reader beliefs, expectations, and emotional states?
3. **Personalization Algorithms**: What methods enable effective narrative adaptation to individual reader preferences?
4. **Creative Collaboration**: How do humans and AI systems co-create narratives in interactive environments?
5. **Emotional Engagement**: What computational models predict and enhance emotional engagement in generated narratives?

---

## 📜 Theoretical Foundation & Narrative Science Literature

### Computational Creativity Theory

**Boden’s Creative Framework (1990)**: Implementation of psychological vs. historical creativity in narrative generation:

```
P-Creative: Novel for individual reader (personalized narrative elements)
H-Creative: Novel for entire narrative domain (unprecedented story structures)
Creativity Assessment: novelty × appropriateness × intentionality
```

**FACE Model (Finke et al., 1992)**: Computational implementation of creative cognition processes:

```
Generative Processes: narrative_idea_generation + creative_combination + conceptual_expansion
Exploratory Processes: coherence_assessment + audience_adaptation + creative_refinement
Creative Product Evaluation: originality_score × narrative_quality × audience_engagement
```

### Narrative Psychology Integration

**Narrative Identity Theory (McAdams, 2001)**: Computational models of personal narrative construction:

```
Narrative Identity = autobiographical_reasoning + meaning_making + temporal_integration
Story Grammar: Setting + Characters + Problem + Actions + Resolution + Coda
Narrative Coherence = temporal_coherence × causal_coherence × thematic_coherence
```

**Transportation Theory (Green & Brock, 2000)**: Mathematical modeling of narrative engagement:

```
Transportation = attention_focus + emotional_engagement + mental_imagery
Engagement Predictors: identification_with_characters + narrative_realism + emotional_valence
Persuasion Effect = transportation_level × message_relevance × reader_susceptibility
```

### Theory of Mind in Narrative Systems

**Reader Model Representation**: Computational models of reader mental states during narrative consumption:

```python
class ReaderMentalModel:
    def __init__(self):
        self.beliefs_about_story = StoryBeliefNetwork()
        self.emotional_state = EmotionalStateVector()
        self.preferences = NarrativePreferenceProfile()
        self.expectations = StoryExpectationModel()
        self.engagement_level = EngagementTracker()

    def update_reader_model(self, narrative_event, reader_response):
        # Update beliefs about story world
        self.beliefs_about_story.incorporate_event(narrative_event)

        # Track emotional response to events
        emotional_response = self.emotion_classifier(reader_response)
        self.emotional_state.update_state(emotional_response)

        # Adjust preference model based on engagement patterns
        self.preferences.adapt_preferences(narrative_event, emotional_response)

        # Update story expectations based on revealed information
        self.expectations.update_expectations(narrative_event, self.beliefs_about_story)
```

### Interactive Storytelling Theory

**Agency-Structure Balance**: Computational models balancing reader agency with narrative coherence:

```
Agency Level = player_choice_impact + narrative_branching_depth + outcome_variability
Structural Constraint = plot_coherence_requirement + character_consistency + thematic_unity
Optimal Balance: maximize(agency) subject to constraint(structural_integrity ≥ threshold)
```

**Branching Narrative Mathematics**:
```
Narrative Complexity = 2^decision_points (exponential growth)
Coherence Maintenance: ∀ branch_i, ∀ branch_j : character_consistency(i,j) ≥ ε
Resource Constraint: total_content_generation ≤ computational_budget
```

---

## 🔍 Research Methodology & System Architecture

### Narrative Generation Pipeline

**Multi-Stage Generation Architecture**:
```python
class NarrativeGenerationPipeline:
    def __init__(self):
        self.story_planner = StoryStructurePlanner()
        self.character_generator = CharacterArchetypeSystem()
        self.scene_generator = SceneCompositionEngine()
        self.dialogue_generator = DialogueGenerationSystem()
        self.reader_adapter = ReaderAdaptationEngine()

    def generate_personalized_narrative(self, reader_profile, story_parameters):
        # Stage 1: High-level story planning
        story_structure = self.story_planner.generate_structure(
            reader_profile.preferred_genres,
            reader_profile.complexity_preference,
            story_parameters.length_constraint
        )

        # Stage 2: Character development with reader theory of mind
        characters = self.character_generator.create_characters(
            story_structure,
            reader_profile.character_preferences,
            reader_profile.identification_patterns
        )

        # Stage 3: Scene-by-scene generation with adaptation
        narrative_sequence = []
        for scene_outline in story_structure.scenes:
            # Generate base scene content
            scene_content = self.scene_generator.generate_scene(
                scene_outline, characters, story_structure.world_state
            )

            # Adapt content based on current reader model
            adapted_scene = self.reader_adapter.adapt_scene_to_reader(
                scene_content, reader_profile.current_state
            )

            narrative_sequence.append(adapted_scene)

            # Update reader model based on predicted response
            predicted_response = self.predict_reader_response(adapted_scene, reader_profile)
            reader_profile.update_model(adapted_scene, predicted_response)

        return narrative_sequence
```

### Theory of Mind Integration Architecture

**Reader State Inference System**:
```python
class ReaderStateInference:
    def __init__(self):
        self.engagement_detector = EngagementSignalProcessor()
        self.preference_learner = PreferenceLearningSystem()
        self.emotion_tracker = EmotionalStateTracker()
        self.expectation_modeler = StoryExpectationModeler()

    def infer_reader_mental_state(self, interaction_history, physiological_signals=None):
        # Multi-modal reader state inference
        engagement_signals = self.engagement_detector.process_signals(
            interaction_history, physiological_signals
        )

        # Infer current emotional state
        emotional_state = self.emotion_tracker.infer_emotion(
            engagement_signals, interaction_history.recent_responses
        )

        # Update preference model through collaborative filtering
        updated_preferences = self.preference_learner.update_preferences(
            interaction_history.choice_patterns, emotional_state
        )

        # Model reader expectations for story development
        story_expectations = self.expectation_modeler.infer_expectations(
            interaction_history.story_state, updated_preferences
        )

        return ReaderMentalState(
            engagement_level=engagement_signals.engagement_score,
            emotional_state=emotional_state,
            preferences=updated_preferences,
            expectations=story_expectations
        )
```

### Adaptive Narrative Control System

**Dynamic Story Adaptation Engine**:
```python
class AdaptiveNarrativeController:
    def __init__(self):
        self.pacing_controller = NarrativePacingSystem()
        self.tension_modulator = TensionCurveModulator()
        self.character_behavior_adapter = CharacterBehaviorSystem()
        self.plot_branch_selector = PlotBranchingSystem()

    def adapt_narrative_realtime(self, current_story_state, reader_state):
        # Adjust narrative pacing based on reader engagement
        pacing_adjustment = self.pacing_controller.calculate_optimal_pacing(
            reader_state.engagement_level,
            reader_state.attention_span,
            current_story_state.tension_level
        )

        # Modulate emotional tension curve
        tension_adjustment = self.tension_modulator.adjust_tension_curve(
            reader_state.emotional_state,
            reader_state.preferences.tension_tolerance,
            current_story_state.emotional_arc
        )

        # Adapt character behavior to reader expectations
        character_adaptations = self.character_behavior_adapter.adapt_characters(
            current_story_state.characters,
            reader_state.character_preferences,
            reader_state.expectations.character_development
        )

        # Select optimal plot branches for reader engagement
        plot_branch_decision = self.plot_branch_selector.select_branch(
            current_story_state.available_branches,
            reader_state.preferences,
            reader_state.agency_desire
        )

        return NarrativeAdaptation(
            pacing_adjustment, tension_adjustment,
            character_adaptations, plot_branch_decision
        )
```

### Creative Collaboration Framework

**Human-AI Co-Creation Model**:
```python
class HumanAICollaborativeStorytelling:
    def __init__(self):
        self.initiative_tracker = InitiativeTrackingSystem()
        self.creative_contribution_assessor = CreativityAssessmentSystem()
        self.collaboration_pattern_analyzer = CollaborationAnalyzer()
        self.creative_feedback_processor = FeedbackIntegrationSystem()

    def manage_collaborative_session(self, human_participant, ai_system):
        collaboration_history = []

        while session_active:
            # Determine who should take creative initiative
            initiative_decision = self.initiative_tracker.determine_initiative(
                collaboration_history,
                human_participant.creative_state,
                ai_system.generation_readiness
            )

            if initiative_decision.actor == ‘human’:
                # Human creates content, AI provides support
                human_contribution = human_participant.create_content()
                ai_support = ai_system.provide_creative_support(human_contribution)
                combined_output = self.integrate_contributions(human_contribution, ai_support)

            else:
                # AI generates content, human provides feedback/modification
                ai_contribution = ai_system.generate_content(collaboration_history)
                human_feedback = human_participant.provide_feedback(ai_contribution)
                combined_output = self.integrate_feedback(ai_contribution, human_feedback)

            # Assess collaborative creativity
            creativity_metrics = self.creative_contribution_assessor.evaluate_creativity(
                combined_output, collaboration_history
            )

            collaboration_history.append({
                ‘contribution’: combined_output,
                ‘creativity_score’: creativity_metrics,
                ‘collaboration_pattern’: initiative_decision,
                ‘participant_satisfaction’: self.measure_satisfaction(human_participant)
            })

        return collaboration_history
```

### Evaluation Framework & Metrics

**Narrative Quality Assessment**:
```python
def evaluate_narrative_quality(generated_narrative, reader_responses):
    """Comprehensive narrative quality evaluation framework"""

    quality_metrics = {
        # Structural coherence measures
        ‘plot_coherence’: assess_plot_coherence(generated_narrative),
        ‘character_consistency’: assess_character_consistency(generated_narrative),
        ‘temporal_consistency’: assess_temporal_coherence(generated_narrative),

        # Engagement and emotional impact
        ‘reader_engagement’: measure_reader_engagement(reader_responses),
        ‘emotional_impact’: assess_emotional_response(reader_responses),
        ‘transportation_level’: measure_narrative_transportation(reader_responses),

        # Creativity and originality
        ‘narrative_originality’: assess_originality(generated_narrative),
        ‘creative_language_use’: evaluate_linguistic_creativity(generated_narrative),
        ‘plot_novelty’: measure_plot_novelty(generated_narrative),

        # Personalization effectiveness
        ‘preference_alignment’: measure_preference_alignment(generated_narrative, reader_profile),
        ‘adaptation_appropriateness’: assess_adaptation_quality(narrative_adaptations),
        ‘reader_satisfaction’: measure_overall_satisfaction(reader_responses)
    }

    # Weighted composite score
    composite_quality = weighted_average(quality_metrics, quality_weights)

    return composite_quality, quality_metrics
```

**Theory of Mind Accuracy Assessment**:
```python
def evaluate_theory_of_mind_accuracy(ai_system, human_participants):
    """Evaluate AI system’s theory of mind capabilities in narrative context"""

    tom_accuracy_metrics = {
        ‘belief_prediction_accuracy’: test_belief_state_predictions(ai_system, human_participants),
        ‘preference_inference_accuracy’: test_preference_predictions(ai_system, human_participants),
        ‘emotion_recognition_accuracy’: test_emotion_recognition(ai_system, human_participants),
        ‘expectation_modeling_accuracy’: test_expectation_predictions(ai_system, human_participants)
    }

    # Correlation with human assessments
    human_tom_ratings = collect_human_tom_assessments(ai_system, human_participants)
    correlation_with_human_judgment = correlate(tom_accuracy_metrics, human_tom_ratings)

    return tom_accuracy_metrics, correlation_with_human_judgment
```

### Mathematical Models for Narrative Generation

**Story Coherence Optimization**:
```
Coherence Score = α×plot_coherence + β×character_consistency + γ×world_consistency
Subject to: narrative_length ≤ L, computational_cost ≤ C, reader_engagement ≥ E_min
```

**Reader Preference Learning Model**:
```
Preference Update: P(t+1) = (1-α)×P(t) + α×observed_preference
Where α = learning_rate × confidence_in_observation
```

**Emotional Arc Optimization**:
```
Optimal Emotional Trajectory: E*(t) = arg min ∫[E_target(t) - E_actual(t)]² dt
Subject to: narrative_constraints and reader_comfort_bounds
```

---

## 🗝️ Decision

We implement a **Prismatic-native application** using:
1. **Blackboard** for shared state and pub/sub of cognitive events.
2. **Trait/Modality Engine** to maintain agent state vectors.
3. **LLM + formal checks** for interpretable decisions.
4. **Replay Framework** for total observability of sessions.

### Architectural Components
- **Input Adapters:** channel connectors and normalizers.
- **Feature Extractors:** linguistic, acoustic, temporal, and graph features.
- **Risk/Value Scorers:** agent ensemble producing normalized indices.
- **Supervisor Agent:** policy engine for escalation/routing.
- **Visualization:** LiveView dashboards, ReplayTimeline overlays.

---

## 🔍 Alternatives Considered
1. **Pure black-box ML** — fast but unexplainable; rejected for safety-critical usage.  
2. **Manual-only operations** — high cognitive load; not scalable; rejected.  
3. **Keyword heuristics** — brittle, high FP/FN; rejected.

---

## 🏗️ Architecture & Data Flow

**Flow:** Input → Normalization → Feature Extraction → Agent Ensemble → Blackboard → Supervisor → Actions → Replay.  

**Data Artifacts:**  
- `.replay.json` (full timeline), `.belief.gml` (belief graph), `.identity.yaml` (state snapshot), `.modality.csv` (intensity series).

**Resilience:** OTP supervision trees, circuit breakers, backpressure; NIFs with safe fallbacks.

---

## 🚀 Implementation Plan

**Phase 1 — Prototype**
- Minimal feature set, baseline scoring, LiveView debug panels.

**Phase 2 — Agent Society**
- Ensemble of scorers, policy supervisor, replay export & visualization.

**Phase 3 — Production**
- Performance tuning, compliance audit, monitoring/telemetry dashboards.

---

## 🧪 Metrics & KPIs

- Latency (p95), throughput, uptime.  
- Precision/Recall on domain ground-truth.  
- Operator load reduction and intervention success metrics.  
- Replay completeness and drift detection.

---

## 🔐 Security & Compliance

- PII redaction, encryption at-rest/in-transit, least-privilege access.  
- Audit logs bound to replay timelines; GDPR/consent capture.  
- Safety rails and red-team adversarial tests.

---

## ⚠️ Risks & Mitigations

- **Model drift** → scheduled evaluation & auto-recalibration.  
- **Adversarial inputs** → filters, anomaly detection, rate limiting.  
- **Over-reliance** → UI that foregrounds uncertainty & human oversight.

---

## 📚 Related Documentation

- [Blackboard System](../../blackboard/README.md) — Shared agent memory  
- [Nabla-Infinity](../../nabla-infinity/README.md) — Recursive introspection  
- [Glossary](../../reference/glossary.md) — Terms and definitions  
- [Appendix](../../reference/appendix.md) — File formats

---

*Status: Draft. This application follows Prismatic documentation standards and ADR-style structure.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
