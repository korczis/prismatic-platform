defmodule Prismatic.Modalities.Definitions.L10Epistemic do
  @moduledoc """
  Layer 10: Epistemic Modalities (8 modalities)

  Epistemic cognition - knowledge awareness, reasoning, belief formation, and
  metacognitive monitoring. These modalities represent higher-order cognitive
  processes involved in knowing, reasoning, and reflecting on knowledge itself.

  ## Theoretical Foundations

  - **Epistemic Cognition** (Kitchener, 1983; Kuhn, 1999)
    - Awareness of knowledge sources, certainty, justification
    - Reflective judgment, epistemic beliefs
  - **Dual Process Theory** (Kahneman, 2011; Evans & Stanovich, 2013)
    - System 1: Fast, automatic, intuitive
    - System 2: Slow, controlled, analytical
  - **Metacognition** (Flavell, 1979; Nelson & Narens, 1990)
    - Monitoring: Assess cognitive states (feeling of knowing, confidence)
    - Control: Regulate cognitive processes (strategy selection, effort allocation)
  - **Reasoning** (Johnson-Laird, 1983; Rips, 1994)
    - Deductive: Logic, validity, syllogisms
    - Inductive: Generalization, probability, Bayesian inference
    - Abductive: Inference to best explanation

  ## Neural Architecture

  - **Prefrontal Cortex (PFC)**: Reasoning, metacognition hub
    - **dlPFC (BA 9/46)**: Working memory, rule-based reasoning
    - **vlPFC (BA 44/45/47)**: Semantic reasoning, controlled retrieval
    - **Frontopolar Cortex (BA 10)**: Metacognition, cognitive branching
    - **Anterior Cingulate Cortex (ACC)**: Conflict monitoring, error detection
  - **Parietal Cortex**: Numerical reasoning, magnitude processing
    - **Intraparietal Sulcus (IPS)**: Approximate number system (ANS)
  - **Temporal Cortex**: Semantic knowledge, conceptual reasoning
    - **Anterior Temporal Lobe (ATL)**: Semantic hub, concept integration

  ## Categories

  - **Knowledge Awareness**: epistemic_awareness, source_monitoring, certainty_judgment
  - **Reasoning**: deductive_reasoning, inductive_reasoning, analogical_reasoning
  - **Metacognition**: metacognitive_monitoring, cognitive_flexibility

  ## Typical Decay

  Epistemic modalities use exponential decay with half-lives ranging from
  45 minutes (reasoning tasks) to 120 minutes (epistemic awareness).
  Reasoning abilities are relatively stable but degrade with cognitive fatigue,
  working memory load, and dual-task interference.

  ## Resonance Patterns

  Epistemic modalities bidirectionally influence:
  - L3 Cognitive (working memory, executive function, problem solving)
  - L5 Meta-cognitive (cognitive monitoring, strategy selection)
  - L7 Attentional (sustained attention, cognitive control)
  - L8 Temporal (temporal reasoning, prospection)

  ## Clinical & Research Relevance

  - **Reasoning Deficits** - Frontal lesions, schizophrenia, autism
  - **Metacognitive Impairment** - Anosognosia, schizophrenia, dementia
  - **Epistemic Uncertainty** - Anxiety, OCD, delusions
  - **Cognitive Flexibility** - Autism, ADHD, aging, Parkinson's
  - **Bayesian Inference** - Delusions (prior bias), autism (weak priors)
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # KNOWLEDGE AWARENESS MODALITIES
  # ==========================================================================

  defmodality(:epistemic_awareness,
    layer: :l10_epistemic,
    name: "Epistemic Awareness (Knowledge of Knowledge)",
    description: """
    Awareness of what one knows, sources of knowledge, and certainty levels.
    Range: 0.0 (no epistemic awareness) to 1.0 (perfect knowledge monitoring).

    **Epistemic Cognition** (Kitchener, 1983; Kuhn, 1999):

    - **Epistemic Beliefs**: Beliefs about knowledge and knowing
      - Nature of knowledge (certain vs tentative)
      - Source of knowledge (authority vs evidence)
      - Justification of knowledge (logic, evidence, intuition)
    - **Reflective Judgment** (King & Kitchener, 1994):
      - 7 stages from pre-reflective to reflective
      - Stage 7: Knowledge is constructed, evidence-based, contextual
    - **Epistemic Metacognition**: Knowing about knowing

    **Neural Architecture** (Fleming & Dolan, 2012; Fleck et al., 2008):

    - **Frontopolar Cortex (FPC)**: BA 10 - Metacognitive hub
      - Medial BA 10: Introspection, self-reflection
      - Lateral BA 10: Cognitive branching, task switching
      - Metacognitive sensitivity: ρ (rho) correlation between confidence and accuracy
      - Fleming et al. (2010): FPC gray matter volume → metacognitive sensitivity

    - **Anterior Cingulate Cortex (ACC)**: Conflict monitoring, uncertainty
      - Dorsal ACC (dACC): Cognitive conflict, error detection
      - Rostral ACC (rACC): Uncertainty monitoring
      - ACC activation → confidence judgments

    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Knowledge manipulation
      - Working memory for knowledge states
      - Reasoning about knowledge

    - **Temporal Poles**: Semantic knowledge, conceptual awareness
      - Anterior temporal lobe (ATL): Semantic hub

    **Epistemic States**:

    1. **Certainty**: Subjective confidence in knowledge
       - High certainty: "I know X is true"
       - Low certainty: "I think X might be true"

    2. **Source Awareness**: Knowledge origin (see source_monitoring)
       - Perception, reasoning, memory, testimony

    3. **Justification**: Basis for knowledge claims
       - Evidence, logic, authority, intuition

    **Metacognitive Sensitivity**:

    - **Type 1 Performance**: Objective accuracy (correct/incorrect)
    - **Type 2 Performance**: Metacognitive sensitivity (confidence calibration)
    - **Meta-d'**: Metacognitive efficiency (Fleming & Lau, 2014)
      - High meta-d': Good calibration (confidence matches accuracy)
      - Low meta-d': Poor calibration (overconfidence or underconfidence)

    **Neurotransmitter Systems**:

    - **Dopamine**: Confidence, uncertainty processing
      - High dopamine → overconfidence (psychosis)
      - Low dopamine → indecisiveness (Parkinson's)

    - **Norepinephrine**: Uncertainty, arousal
      - LC-NE system: Uncertainty-driven exploration

    **Measurement**:

    1. **Reflective Judgment Interview (RJI)**:
       - Ill-structured problems (e.g., "How do you know chemical additives are safe?")
       - Score 1-7 (pre-reflective → reflective)

    2. **Epistemic Beliefs Questionnaire**:
       - Certainty of knowledge (certain vs tentative)
       - Source of knowledge (authority vs reason/evidence)

    3. **Confidence Ratings**: Metacognitive sensitivity
       - Task performance + confidence judgment
       - Calculate meta-d', type-2 ROC

    4. **Feeling of Knowing (FOK)**: Judge ability to recognize answer
       - Recall failure → FOK rating → recognition test
       - FOK accuracy: Gamma correlation

    **Individual Differences**:

    - **High epistemic awareness**: Scientists, philosophers, critical thinkers
    - **Low epistemic awareness**: Dogmatism, overconfidence, Dunning-Kruger effect
    - **Development**: Increases with education, especially graduate training

    **Clinical Relevance**:

    - **Anosognosia**: Lack of awareness of deficits (frontal lesions)
      - Stroke, dementia, schizophrenia
      - Frontopolar/ACC damage → impaired self-awareness

    - **Schizophrenia**: Impaired metacognition
      - Low metacognitive sensitivity (meta-d')
      - Delusions: Incorrect high confidence (certainty about false beliefs)
      - Hallucinations: Misattribution of internal to external source

    - **Autism**: Altered epistemic certainty
      - "Theory of Mind" deficits → difficulty inferring others' knowledge
      - Alexithymia: Difficulty identifying own emotional states

    - **Anxiety/OCD**: Intolerance of uncertainty
      - Low epistemic confidence → compulsive checking
      - Need for certainty → rigidity

    **Interventions**:

    - **Metacognitive Training**: Improve confidence calibration
      - MCT for psychosis (Moritz et al., 2014): ↓ delusions, ↑ metacognition
    - **Critical Thinking Courses**: Enhance reflective judgment
    - **Mindfulness**: Increase metacognitive awareness
    - **Socratic Questioning**: Challenge epistemic assumptions

    **Decay** (120 min): Epistemic awareness stable long-term but degrades with cognitive fatigue.
    Restored by reflection, rest, metacognitive prompts.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 120 minutes (slow decay, stable)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["epistemic_awareness", "metacognition", "reflective_judgment", "certainty"],
    metadata: %{
      category: "knowledge_awareness",
      brain_regions: [
        "FPC_BA10_frontopolar_cortex_metacognitive_hub_medial_introspection_lateral_branching",
        "ACC_anterior_cingulate_cortex_dACC_conflict_rACC_uncertainty_confidence",
        "dlPFC_BA9_46_knowledge_manipulation_WM_reasoning",
        "temporal_poles_ATL_semantic_knowledge_conceptual_awareness"
      ],
      neurotransmitters: [
        "dopamine_confidence_uncertainty_high_overconfidence_psychosis_low_indecisiveness_parkinsons",
        "norepinephrine_LC_NE_uncertainty_driven_exploration_arousal"
      ],
      epistemic_cognition: [
        "kitchener_1983_kuhn_1999_beliefs_about_knowledge_knowing",
        "reflective_judgment_king_kitchener_1994_7_stages_pre_reflective_to_reflective",
        "epistemic_metacognition_knowing_about_knowing"
      ],
      epistemic_states: [
        "certainty_subjective_confidence_high_know_true_low_think_might",
        "source_awareness_origin_perception_reasoning_memory_testimony",
        "justification_basis_evidence_logic_authority_intuition"
      ],
      metacognitive_sensitivity: [
        "type_1_performance_objective_accuracy_correct_incorrect",
        "type_2_performance_metacognitive_sensitivity_confidence_calibration",
        "meta_d_prime_fleming_lau_2014_efficiency_high_good_low_poor"
      ],
      measurement: [
        "reflective_judgment_interview_RJI_ill_structured_1_7",
        "epistemic_beliefs_questionnaire_certainty_source",
        "confidence_ratings_meta_d_type_2_ROC",
        "feeling_of_knowing_FOK_gamma_correlation"
      ],
      clinical: [
        "anosognosia_lack_awareness_deficits_frontal_lesions_stroke_dementia",
        "schizophrenia_impaired_metacognition_low_meta_d_delusions_hallucinations",
        "autism_altered_certainty_theory_mind_alexithymia",
        "anxiety_OCD_intolerance_uncertainty_low_confidence_checking"
      ],
      interventions: [
        "metacognitive_training_MCT_psychosis_moritz_2014_delusions_metacognition",
        "critical_thinking_courses_reflective_judgment",
        "mindfulness_metacognitive_awareness",
        "socratic_questioning_challenge_assumptions"
      ]
    }
  )

  defresonance(:epistemic_awareness,
    influences: [
      # Epistemic awareness → metacognitive monitoring (immediate)
      {:metacognitive_monitoring, 0.9, delay: 0},
      # Epistemic awareness → source monitoring (immediate)
      {:source_monitoring, 0.8, delay: 0},
      # Epistemic awareness → certainty judgment (immediate)
      {:certainty_judgment, 0.8, delay: 0},
      # Epistemic awareness → critical thinking (30s)
      {:critical_thinking, 0.7, delay: 30},
      # Epistemic awareness → cognitive flexibility (60s)
      {:cognitive_flexibility, 0.6, delay: 60}
    ]
  )

  defmodality(:source_monitoring,
    layer: :l10_epistemic,
    name: "Source Monitoring (Memory Source Attribution)",
    description: """
    Ability to identify the origin of knowledge/memories (perception, imagination, reasoning).
    Range: 0.0 (no source awareness) to 1.0 (perfect source attribution).

    **Source Monitoring Framework** (Johnson et al., 1993):

    - **External Source Monitoring**: Distinguish between external sources
      - Speaker A vs Speaker B
      - Context A vs Context B
    - **Internal Source Monitoring**: Distinguish between internal sources
      - Thought vs imagination
      - Intention vs action
    - **Reality Monitoring**: Distinguish external (perceived) vs internal (imagined)
      - Perception: Rich perceptual details, spatial/temporal context
      - Imagination: Cognitive operations,少 sensory detail

    **Neural Architecture** (Mitchell & Johnson, 2009; Simons et al., 2006):

    - **Medial Prefrontal Cortex (mPFC)**: Source evaluation, self-reference
      - BA 9/10: Distinguish self-generated vs external
      - Damage → confabulation, false memories

    - **Hippocampus**: Contextual binding, episodic memory
      - Bind content to source context (where, when, who)
      - Damage → source amnesia (know fact, not source)

    - **Ventrolateral PFC (vlPFC)**: BA 44/45/47 - Controlled retrieval
      - Retrieval of source details
      - Left vlPFC: Verbal source monitoring

    - **Parietal Cortex**: Recollection, source memory
      - Left parietal: Successful source retrieval
      - Right parietal: Familiarity (no source)

    **Source Memory vs Item Memory**:

    - **Item Memory**: "Did I see this word?" (recognition)
    - **Source Memory**: "Did I see or imagine this word?" (source attribution)
    - **Dissociation**: Hippocampal damage → impaired source, preserved item

    **Reality Monitoring** (Johnson & Raye, 1981):

    - **Perceived Events**: Rich sensory detail, spatial/temporal context, automatic
    - **Imagined Events**: Cognitive operations (effort, reasoning), less sensory detail
    - **Confusion**: Imagination inflation (imagine → believe perceived)
      - Garry et al. (1996): Imagining childhood event → ↑ confidence it occurred

    **Neurotransmitter Systems**:

    - **Dopamine**: Reality monitoring, prediction error
      - High dopamine (psychosis) → internal confused with external (hallucinations)
      - Dopamine D2 antagonists (antipsychotics) → ↓ hallucinations

    - **Acetylcholine**: Hippocampal encoding, contextual binding
      - Cholinergic lesions → source amnesia

    **Measurement**:

    1. **Source Memory Test**:
       - Study: Words from List A (red), List B (blue)
       - Test: "Was this word from red or blue list?" (source)
       - Item memory: "Was this word presented?" (recognition)

    2. **Reality Monitoring Test**:
       - Study: See pictures + imagine objects
       - Test: "Did you see or imagine this?"

    3. **Imagination Inflation Paradigm** (Garry et al., 1996):
       - Pre-test: Rate confidence in childhood events
       - Imagine some events
       - Post-test: Re-rate confidence (↑ for imagined events)

    4. **Deese-Roediger-McDermott (DRM) Paradigm**:
       - Study: bed, rest, awake, tired... (no "sleep")
       - Test: "Did you see 'sleep'?" → False memory (internal generation)

    **Individual Differences**:

    - **High source monitoring**: Detail-oriented, skeptical, older adults (compensate)
    - **Low source monitoring**: Confabulation, schizophrenia, frontal lesions
    - **Children**: Poor source monitoring (develop with age, PFC maturation)

    **Clinical Relevance**:

    - **Schizophrenia**: Impaired reality monitoring
      - Hallucinations: Internal speech misattributed to external source
      - Delusions: Internally generated thoughts perceived as external insertions
      - Frith (1992): Forward model deficit → self-generated not recognized

    - **Source Amnesia**: Hippocampal damage
      - Clive Wearing: Knows facts, can't remember learning them
      - Korsakoff's syndrome: Confabulation (fill source gaps)

    - **False Memories**: Misinformation effect, imagination inflation
      - Eyewitness testimony: Post-event misinformation → false memories
      - Loftus & Palmer (1974): "Smashed" vs "hit" → false memory of broken glass

    - **Confabulation**: Frontal lesions, Korsakoff's
      - Spontaneous confabulation: Unprompted false memories
      - Provoked confabulation: Fill gaps when prompted

    **Interventions**:

    - **Source Monitoring Training**: Attend to source details during encoding
    - **Cognitive Interview**: Reinstate context → improve source memory
    - **MCT (Metacognitive Training)**: Reality monitoring exercises (psychosis)
    - **Antipsychotics**: Dopamine D2 antagonists → ↓ hallucinations (source errors)

    **Decay** (60 min): Source memory decays faster than item memory.
    Source details fade while gist remains. Restored by context reinstatement.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 60 minutes (faster decay than item memory)
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["source_monitoring", "reality_monitoring", "memory_source", "hippocampus"],
    metadata: %{
      category: "knowledge_awareness",
      brain_regions: [
        "mPFC_medial_prefrontal_cortex_BA9_10_source_evaluation_self_external",
        "hippocampus_contextual_binding_episodic_where_when_who_source_amnesia",
        "vlPFC_BA44_45_47_controlled_retrieval_source_details_left_verbal",
        "parietal_cortex_left_source_retrieval_right_familiarity_no_source"
      ],
      neurotransmitters: [
        "dopamine_reality_monitoring_high_psychosis_internal_external_hallucinations_D2_antagonists",
        "acetylcholine_hippocampal_encoding_contextual_binding_lesions_source_amnesia"
      ],
      source_monitoring_framework: [
        "johnson_1993_external_speaker_A_B_context_A_B",
        "internal_thought_imagination_intention_action",
        "reality_monitoring_external_perceived_internal_imagined_sensory_detail"
      ],
      source_vs_item: [
        "item_memory_did_I_see_word_recognition",
        "source_memory_did_I_see_or_imagine_attribution",
        "dissociation_hippocampal_damage_impaired_source_preserved_item"
      ],
      reality_monitoring: [
        "perceived_rich_sensory_spatial_temporal_automatic",
        "imagined_cognitive_operations_effort_less_sensory",
        "imagination_inflation_garry_1996_imagine_believe_perceived"
      ],
      measurement: [
        "source_memory_test_list_A_red_B_blue_attribution",
        "reality_monitoring_test_see_imagine_pictures_objects",
        "imagination_inflation_garry_1996_confidence_childhood_events",
        "DRM_paradigm_bed_rest_awake_false_memory_sleep_internal"
      ],
      clinical: [
        "schizophrenia_impaired_reality_hallucinations_internal_external_frith_1992",
        "source_amnesia_hippocampal_damage_clive_wearing_korsakoff_confabulation",
        "false_memories_misinformation_eyewitness_loftus_palmer_1974",
        "confabulation_frontal_lesions_korsakoff_spontaneous_provoked"
      ],
      interventions: [
        "source_monitoring_training_attend_details_encoding",
        "cognitive_interview_reinstate_context_improve_source",
        "MCT_metacognitive_training_reality_monitoring_psychosis",
        "antipsychotics_dopamine_D2_antagonists_hallucinations"
      ]
    }
  )

  defresonance(:source_monitoring,
    influences: [
      # Source monitoring → reality monitoring (immediate)
      {:reality_testing, 0.8, delay: 0},
      # Source monitoring → episodic memory (30s)
      {:episodic_memory, 0.7, delay: 30},
      # Source monitoring → certainty judgment (30s)
      {:certainty_judgment, 0.6, delay: 30},
      # Source monitoring → contextual memory (60s)
      {:contextual_memory, 0.6, delay: 60}
    ]
  )

  defmodality(:certainty_judgment,
    layer: :l10_epistemic,
    name: "Certainty Judgment (Confidence Calibration)",
    description: """
    Subjective confidence in knowledge/decisions, confidence calibration.
    Range: 0.0 (complete uncertainty) to 1.0 (absolute certainty).

    **Confidence & Calibration** (Lichtenstein et al., 1982):

    - **Confidence**: Subjective probability of being correct
      - 50% (guessing) to 100% (certain)
    - **Calibration**: Match between confidence and accuracy
      - Perfect calibration: Confidence = Accuracy
      - Overconfidence: Confidence > Accuracy (common)
      - Underconfidence: Confidence < Accuracy (rare)
    - **Resolution**: Ability to discriminate correct from incorrect via confidence

    **Neural Architecture** (De Martino et al., 2013; Rolls et al., 2010):

    - **Rostral Anterior Cingulate Cortex (rACC)**: Confidence signals
      - BA 24/32: Confidence encoding (higher for high confidence)
      - Value-based confidence (expected value × certainty)

    - **Frontopolar Cortex (FPC)**: BA 10 - Metacognitive sensitivity
      - Gray matter volume → metacognitive ability (Fleming et al., 2010)

    - **Ventromedial PFC (vmPFC)**: Subjective value, confidence
      - Damage → impaired confidence judgments

    - **Orbitofrontal Cortex (OFC)**: Uncertainty, expected value
      - BA 11/47: Value computation under uncertainty

    - **Striatum**: Prediction error, confidence updating
      - Ventral striatum: Reward prediction error (RPE)
      - Dopamine burst → positive RPE → ↑ confidence

    **Confidence Computations**:

    1. **Signal Detection Theory (SDT)**:
       - Confidence reflects distance from decision boundary
       - Greater evidence → higher confidence

    2. **Bayesian Confidence**:
       - Posterior probability given evidence
       - Confidence = P(Hypothesis | Evidence)

    3. **Evidence Accumulation Models** (Drift-Diffusion Model):
       - Confidence based on accumulated evidence
       - Faster RT + correct → high confidence
       - Slow RT + correct → lower confidence

    **Neurotransmitter Systems**:

    - **Dopamine**: Confidence, optimism bias
      - High dopamine → overconfidence
      - Low dopamine (Parkinson's) → indecisiveness, low confidence
      - Parkinson's + L-DOPA → impulsive confidence

    - **Norepinephrine**: Uncertainty, arousal
      - High NE (stress) → underconfidence, cautious

    - **Serotonin**: Confidence in punishment
      - Low 5-HT → risk aversion, low confidence in risky choices

    **Overconfidence Bias**:

    - **Hard-easy effect**: Overconfidence on hard tasks, underconfidence on easy
    - **Dunning-Kruger effect**: Low-competence individuals overestimate ability
      - Kruger & Dunning (1999): Bottom quartile thinks they're above average
    - **Hindsight bias**: "I knew it all along" (outcome known → overconfidence in prediction)

    **Measurement**:

    1. **Confidence Ratings**: After each decision, rate confidence (50-100%)
       - Calibration curve: Plot confidence vs accuracy
       - Perfect calibration: 45° line

    2. **Brier Score**: Calibration metric
       - BS = mean((confidence - outcome)^2)
       - Lower = better calibration

    3. **Metacognitive Sensitivity (meta-d')**:
       - Signal detection analysis of confidence
       - Type-2 ROC curve (confidence discrimination)

    4. **Wagering Paradigm**: Bet on correctness (high/low wager)
       - Metacognitive sensitivity via wagering accuracy

    **Individual Differences**:

    - **High calibration**: Experts in domain, forecasters, older adults (compensate)
    - **Overconfidence**: Novices, men (on average), narcissists
    - **Underconfidence**: Anxiety, depression, impostor syndrome

    **Clinical Relevance**:

    - **Delusions (Schizophrenia)**: Extreme overconfidence
      - High certainty in false beliefs (jumping to conclusions bias)
      - Garety et al. (1991): Beads task → fewer beads to decide

    - **Obsessive-Compulsive Disorder (OCD)**: Low confidence
      - Intolerance of uncertainty → compulsive checking
      - Memory distrust → doubt ("Did I lock the door?")

    - **Anosognosia**: Overconfidence in impaired abilities
      - Frontal lesions → unaware of deficits → overconfident in performance

    - **Depression**: Underconfidence, pessimism
      - Negative bias → underestimate ability

    - **Parkinson's Disease**: Low confidence, indecisiveness
      - Dopamine depletion → difficulty committing to decisions

    **Interventions**:

    - **Calibration Training**: Feedback on confidence accuracy
      - Improves calibration over time
    - **Consider-the-opposite**: Reduce overconfidence
      - "What evidence contradicts my belief?"
    - **Metacognitive Training (MCT)**: Psychosis
      - ↓ jumping to conclusions, ↑ calibration
    - **Confidence priming**: Manipulate confidence via subliminal priming

    **Decay** (45 min): Confidence decays with time (confidence-accuracy gap widens).
    Immediate confidence more accurate than delayed. Restored by evidence review.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 45 minutes (moderate decay, confidence-accuracy gap widens)
    decay_params: %{half_life: 2700},
    unit: "normalized",
    tags: ["certainty_judgment", "confidence", "calibration", "metacognition"],
    metadata: %{
      category: "knowledge_awareness",
      brain_regions: [
        "rACC_rostral_anterior_cingulate_cortex_BA24_32_confidence_signals_encoding",
        "FPC_BA10_frontopolar_metacognitive_sensitivity_gray_matter_fleming_2010",
        "vmPFC_ventromedial_PFC_subjective_value_confidence_damage_impaired",
        "OFC_orbitofrontal_cortex_BA11_47_uncertainty_expected_value",
        "striatum_prediction_error_confidence_updating_RPE_dopamine"
      ],
      neurotransmitters: [
        "dopamine_confidence_optimism_high_overconfidence_low_parkinsons_indecisiveness_L_DOPA_impulsive",
        "norepinephrine_uncertainty_arousal_high_stress_underconfidence_cautious",
        "serotonin_confidence_punishment_low_5HT_risk_aversion_low_risky"
      ],
      confidence_calibration: [
        "lichtenstein_1982_confidence_subjective_probability_50_100",
        "calibration_confidence_accuracy_perfect_line_overconfidence_common_underconfidence_rare",
        "resolution_discriminate_correct_incorrect_confidence"
      ],
      confidence_computations: [
        "signal_detection_theory_distance_decision_boundary_greater_evidence_higher",
        "bayesian_confidence_posterior_probability_P_hypothesis_evidence",
        "evidence_accumulation_drift_diffusion_faster_RT_correct_high_slow_lower"
      ],
      overconfidence_bias: [
        "hard_easy_effect_overconfidence_hard_underconfidence_easy",
        "dunning_kruger_low_competence_overestimate_kruger_1999_bottom_quartile",
        "hindsight_bias_knew_all_along_outcome_known_overconfidence"
      ],
      measurement: [
        "confidence_ratings_after_decision_50_100_calibration_curve_45_line",
        "brier_score_BS_mean_confidence_outcome_squared_lower_better",
        "metacognitive_sensitivity_meta_d_type_2_ROC_confidence_discrimination",
        "wagering_paradigm_bet_correctness_high_low_accuracy"
      ],
      clinical: [
        "delusions_schizophrenia_extreme_overconfidence_jumping_conclusions_garety_1991_beads",
        "OCD_low_confidence_intolerance_uncertainty_checking_memory_distrust",
        "anosognosia_overconfidence_impaired_frontal_lesions_unaware_deficits",
        "depression_underconfidence_pessimism_negative_bias_underestimate",
        "parkinsons_low_confidence_indecisiveness_dopamine_depletion"
      ],
      interventions: [
        "calibration_training_feedback_confidence_accuracy_improves_time",
        "consider_opposite_reduce_overconfidence_contradicts_belief",
        "MCT_metacognitive_training_psychosis_jumping_conclusions_calibration",
        "confidence_priming_manipulate_subliminal"
      ]
    }
  )

  defresonance(:certainty_judgment,
    influences: [
      # Certainty → decision making (immediate)
      {:decision_making, 0.8, delay: 0},
      # Certainty → metacognitive monitoring (immediate)
      {:metacognitive_monitoring, 0.7, delay: 0},
      # Certainty → epistemic awareness (30s)
      {:epistemic_awareness, 0.7, delay: 30},
      # Certainty → risk assessment (60s)
      {:risk_assessment, 0.6, delay: 60}
    ]
  )

  # ==========================================================================
  # REASONING MODALITIES
  # ==========================================================================

  defmodality(:deductive_reasoning,
    layer: :l10_epistemic,
    name: "Deductive Reasoning (Logical Inference)",
    description: """
    Ability to derive logical conclusions from premises (if premises true, conclusion must be true).
    Range: 0.0 (no logical reasoning) to 1.0 (perfect deductive logic).

    **Deductive Logic** (Rips, 1994; Johnson-Laird, 1983):

    - **Validity**: Conclusion follows logically from premises
      - Valid: If premises true, conclusion must be true
      - Invalid: Conclusion may be false even if premises true
    - **Soundness**: Valid + true premises → true conclusion
    - **Logical Forms**:
      - Modus Ponens: If P then Q; P; therefore Q (valid)
      - Modus Tollens: If P then Q; not Q; therefore not P (valid)
      - Affirming the Consequent: If P then Q; Q; therefore P (invalid)
      - Denying the Antecedent: If P then Q; not P; therefore not Q (invalid)

    **Theories of Deductive Reasoning**:

    1. **Mental Logic** (Rips, 1994; Braine, 1978):
       - Mental inference rules (like formal logic)
       - Apply rules to derive conclusions

    2. **Mental Models** (Johnson-Laird, 1983):
       - Build mental models of situations described by premises
       - Conclusion valid if true in all models
       - More models → harder reasoning

    3. **Dual Process Theory** (Evans & Stanovich, 2013):
       - **System 1**: Heuristic, belief-based (belief bias)
       - **System 2**: Analytic, rule-based (logic)

    **Neural Architecture** (Knauff, 2009; Prado et al., 2011):

    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Logical reasoning hub
      - Working memory for premises and rules
      - Rule application, relational reasoning
      - Left dlPFC: Verbal reasoning
      - Right dlPFC: Spatial reasoning

    - **Rostrolateral PFC (rlPFC)**: BA 10 - Relational integration
      - Integrate multiple relations (complex reasoning)

    - **Parietal Cortex**: Relational processing
      - Left parietal (BA 39/40): Analogical reasoning, rule retrieval

    - **Anterior Cingulate Cortex (ACC)**: Conflict detection
      - Belief-logic conflict (belief bias)

    **Reasoning Biases**:

    1. **Belief Bias**: Accept believable conclusions, reject unbelievable (ignore logic)
       - "All mammals walk; Whales are mammals; Therefore whales walk" (valid, unbelievable → rejected)

    2. **Matching Bias**: Focus on items matching premise content
       - Wason selection task: If vowel (E), then even (4)
       - Most select E and 4 (correct: E and 7 to test falsification)

    3. **Confirmation Bias**: Seek confirming, ignore disconfirming evidence

    **Neurotransmitter Systems**:

    - **Dopamine**: Working memory, cognitive flexibility
      - dlPFC dopamine → reasoning ability
      - Inverted-U: Optimal at moderate DA

    - **Acetylcholine**: Attention, rule learning

    **Measurement**:

    1. **Syllogistic Reasoning**:
       - "All A are B; All B are C; Therefore all A are C" (valid)
       - Measure accuracy, response time

    2. **Wason Selection Task** (1968):
       - If vowel, then even number
       - Turn cards: E, K, 4, 7
       - Correct: E and 7 (only ~10% get it right)

    3. **Conditional Reasoning**:
       - Modus Ponens, Modus Tollens, Affirming Consequent, Denying Antecedent
       - Measure endorsement rates

    4. **Raven's Progressive Matrices**:
       - Nonverbal reasoning, pattern completion
       - Fluid intelligence (Gf)

    **Individual Differences**:

    - **High deductive**: Mathematicians, philosophers, programmers, high IQ
    - **Low deductive**: Frontal lesions, schizophrenia, low education
    - **Training effects**: Logic courses → ↑ deductive reasoning

    **Clinical Relevance**:

    - **Schizophrenia**: Impaired deductive reasoning
      - Jumping to conclusions (fewer premises)
      - Delusions: Faulty logical inference (overconfidence in invalid conclusions)

    - **Frontal Lesions**: Impaired rule-based reasoning
      - dlPFC damage → poor syllogistic reasoning
      - Preserved simple, impaired complex reasoning

    - **Autism**: Reduced belief bias (more logical)
      - Less influenced by believability, more by validity
      - Stronger System 2 (analytic) over System 1 (heuristic)

    - **Aging**: ↓ deductive reasoning (prefrontal decline)
      - Working memory load → impaired reasoning

    **Interventions**:

    - **Logic Training**: Improve deductive reasoning
      - Teaching logical forms, practice problems
    - **Working Memory Training**: ↑ reasoning capacity (controversial transfer)
    - **Mindware**: Teach cognitive tools (logic rules, probabilistic reasoning)

    **Decay** (45 min): Deductive reasoning stable but degrades with working memory load, fatigue.
    Restored by rest, reduced cognitive load.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 45 minutes (moderate decay with fatigue)
    decay_params: %{half_life: 2700},
    unit: "normalized",
    tags: ["deductive_reasoning", "logic", "syllogism", "dlPFC"],
    metadata: %{
      category: "reasoning",
      brain_regions: [
        "dlPFC_BA9_46_logical_reasoning_hub_WM_premises_rules_left_verbal_right_spatial",
        "rlPFC_BA10_rostrolateral_relational_integration_complex_reasoning",
        "parietal_cortex_left_BA39_40_analogical_reasoning_rule_retrieval",
        "ACC_anterior_cingulate_conflict_detection_belief_logic"
      ],
      neurotransmitters: [
        "dopamine_WM_cognitive_flexibility_dlPFC_reasoning_inverted_U_optimal_moderate",
        "acetylcholine_attention_rule_learning"
      ],
      deductive_logic: [
        "rips_1994_johnson_laird_1983_validity_conclusion_follows_premises",
        "soundness_valid_true_premises_true_conclusion",
        "modus_ponens_if_P_then_Q_P_therefore_Q_valid",
        "modus_tollens_if_P_then_Q_not_Q_therefore_not_P_valid",
        "affirming_consequent_if_P_then_Q_Q_therefore_P_invalid",
        "denying_antecedent_if_P_then_Q_not_P_therefore_not_Q_invalid"
      ],
      theories: [
        "mental_logic_rips_1994_braine_1978_inference_rules_formal",
        "mental_models_johnson_laird_1983_situations_models_more_harder",
        "dual_process_evans_stanovich_2013_system_1_heuristic_belief_system_2_analytic_logic"
      ],
      reasoning_biases: [
        "belief_bias_accept_believable_reject_unbelievable_ignore_logic",
        "matching_bias_wason_selection_E_4_correct_E_7_falsification",
        "confirmation_bias_seek_confirming_ignore_disconfirming"
      ],
      measurement: [
        "syllogistic_reasoning_all_A_B_all_B_C_therefore_A_C_valid",
        "wason_selection_task_1968_vowel_even_E_K_4_7_correct_E_7_10_percent",
        "conditional_reasoning_modus_ponens_tollens_affirming_denying",
        "ravens_progressive_matrices_nonverbal_pattern_fluid_intelligence_Gf"
      ],
      clinical: [
        "schizophrenia_impaired_jumping_conclusions_fewer_premises_delusions_faulty_inference",
        "frontal_lesions_impaired_rule_based_dlPFC_damage_syllogistic",
        "autism_reduced_belief_bias_more_logical_validity_system_2_analytic",
        "aging_decrease_deductive_prefrontal_decline_WM_load"
      ],
      interventions: [
        "logic_training_improve_deductive_logical_forms_practice",
        "WM_training_reasoning_capacity_controversial_transfer",
        "mindware_cognitive_tools_logic_rules_probabilistic"
      ]
    }
  )

  defresonance(:deductive_reasoning,
    influences: [
      # Deductive → problem solving (immediate)
      {:problem_solving, 0.8, delay: 0},
      # Deductive → working memory (immediate)
      {:working_memory, 0.7, delay: 0},
      # Deductive → inductive reasoning (30s)
      {:inductive_reasoning, 0.6, delay: 30},
      # Deductive → cognitive flexibility (60s)
      {:cognitive_flexibility, 0.5, delay: 60}
    ]
  )

  defmodality(:inductive_reasoning,
    layer: :l10_epistemic,
    name: "Inductive Reasoning (Generalization from Examples)",
    description: """
    Ability to infer general principles from specific examples, probabilistic inference.
    Range: 0.0 (no inductive ability) to 1.0 (perfect generalization and prediction).

    **Inductive Inference** (Holland et al., 1986; Tenenbaum et al., 2011):

    - **Generalization**: Specific instances → General rule
      - "All observed swans are white" → "All swans are white" (invalid - black swans exist)
    - **Prediction**: Past patterns → Future outcomes
    - **Probabilistic**: Conclusions probable, not certain (unlike deduction)
    - **Types**:
      - **Categorical induction**: Category-based generalization
      - **Causal induction**: Infer cause-effect relationships
      - **Analogical reasoning**: Transfer knowledge via similarity

    **Bayesian Inductive Inference** (Tenenbaum et al., 2011):

    - **Bayes' Theorem**: P(H|D) = P(D|H) × P(H) / P(D)
      - Posterior: P(H|D) - probability of hypothesis given data
      - Likelihood: P(D|H) - probability of data given hypothesis
      - Prior: P(H) - initial probability of hypothesis
    - **Bayesian Brain Hypothesis**: Brain performs approximate Bayesian inference
      - Delusions: Over-weighted priors (strong prior, ignore evidence)
      - Autism: Under-weighted priors (weak prior, over-sensitive to sensory data)

    **Neural Architecture** (Donoso et al., 2014; Badre, 2008):

    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Rule abstraction, generalization
      - Extract abstract rules from examples
      - Transfer rules to new contexts

    - **Frontopolar Cortex (FPC)**: BA 10 - Relational reasoning
      - Second-order relational reasoning (relations between relations)

    - **Striatum**: Reinforcement learning, prediction
      - Prediction error (PE): Outcome - Expected
      - Dopamine: PE signal (burst = positive PE, dip = negative PE)

    - **Hippocampus**: Pattern completion, generalization
      - Extract statistical regularities
      - Transfer learning to new contexts

    - **Ventromedial PFC (vmPFC)**: Value-based induction
      - Generalize value across stimuli

    **Inductive Biases**:

    1. **Availability Heuristic**: Judge frequency by ease of recall
       - Vivid examples → overestimate probability
       - Tversky & Kahneman (1974): Plane crashes (vivid) > car crashes (more common)

    2. **Representativeness Heuristic**: Judge probability by similarity to prototype
       - Ignore base rates
       - "Linda is a bank teller" vs "Linda is feminist bank teller" (conjunction fallacy)

    3. **Confirmation Bias**: Seek confirming evidence, ignore disconfirming

    4. **Sample Size Neglect**: Ignore sample size in generalizations
       - Law of small numbers (Tversky & Kahneman, 1971)

    **Neurotransmitter Systems**:

    - **Dopamine**: Prediction error, reinforcement learning
      - Phasic dopamine: PE signal (Schultz, 1998)
      - High DA → over-learning (overgeneralization)
      - Low DA (Parkinson's) → impaired learning from feedback

    - **Norepinephrine**: Uncertainty, exploration
      - High NE → shift from exploitation to exploration

    **Measurement**:

    1. **Category Learning**:
       - Learn to classify novel stimuli into categories
       - Measure generalization to new exemplars

    2. **Probabilistic Classification**:
       - Weather prediction task: Cues → Outcomes (probabilistic)
       - Striatum-dependent gradual learning

    3. **Analogical Reasoning**:
       - A:B :: C:? (e.g., puppy:dog :: kitten:cat)
       - Measure relational mapping

    4. **Causal Learning**:
       - Observe covariations → infer causation
       - Measure causal strength judgments

    **Individual Differences**:

    - **High inductive**: Scientists, pattern-finders, high IQ, statisticians
    - **Low inductive**: Frontal/striatal lesions, Parkinson's, low education
    - **Overgeneralization**: Anxiety (threat generalization), PTSD

    **Clinical Relevance**:

    - **Parkinson's Disease**: Impaired inductive learning
      - Dopamine depletion → poor feedback-based learning
      - Impaired prediction, generalization

    - **Schizophrenia**: Altered inductive inference
      - Delusions: Over-weighted priors (jump to conclusions)
      - Hallucinations: Anomalous prediction errors

    - **Autism**: Weak prior bias (Bayesian account)
      - Pellicano & Burr (2012): Under-weighted priors → over-rely on sensory data
      - Less generalization, more literal interpretation

    - **Anxiety/PTSD**: Overgeneralization of threat
      - Conditioned fear → generalize to safe stimuli
      - Impaired safety learning (extinction)

    **Interventions**:

    - **Cognitive Bias Modification (CBM)**: Reduce threat generalization (anxiety)
    - **Statistical Training**: Improve inductive reasoning (sample size, base rates)
    - **Dopaminergic Medication**: Improve learning (Parkinson's)
    - **Analogical Reasoning Training**: Transfer learning

    **Decay** (60 min): Inductive knowledge stable but degrades without reinforcement.
    Generalization weakens with time. Restored by re-exposure to examples.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 60 minutes (moderate decay)
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["inductive_reasoning", "generalization", "bayesian", "prediction"],
    metadata: %{
      category: "reasoning",
      brain_regions: [
        "dlPFC_BA9_46_rule_abstraction_generalization_extract_transfer",
        "FPC_BA10_frontopolar_relational_reasoning_second_order",
        "striatum_reinforcement_learning_prediction_PE_dopamine_burst_dip",
        "hippocampus_pattern_completion_generalization_statistical_regularities",
        "vmPFC_ventromedial_value_based_induction_generalize_value"
      ],
      neurotransmitters: [
        "dopamine_prediction_error_phasic_schultz_1998_high_overgeneralization_low_parkinsons_impaired",
        "norepinephrine_uncertainty_exploration_high_shift_exploitation_exploration"
      ],
      inductive_inference: [
        "holland_1986_tenenbaum_2011_generalization_specific_general_rule",
        "prediction_past_patterns_future_outcomes",
        "probabilistic_conclusions_probable_not_certain_unlike_deduction",
        "types_categorical_causal_analogical"
      ],
      bayesian_inference: [
        "bayes_theorem_P_H_D_likelihood_prior_posterior",
        "bayesian_brain_hypothesis_approximate_inference",
        "delusions_over_weighted_priors_strong_ignore_evidence",
        "autism_under_weighted_priors_weak_over_sensitive_sensory"
      ],
      inductive_biases: [
        "availability_heuristic_frequency_ease_recall_vivid_tversky_kahneman_1974",
        "representativeness_heuristic_similarity_prototype_ignore_base_rates_linda_conjunction_fallacy",
        "confirmation_bias_seek_confirming_ignore_disconfirming",
        "sample_size_neglect_law_small_numbers_tversky_kahneman_1971"
      ],
      measurement: [
        "category_learning_classify_novel_generalization_new_exemplars",
        "probabilistic_classification_weather_prediction_cues_outcomes_striatum",
        "analogical_reasoning_A_B_C_puppy_dog_kitten_cat",
        "causal_learning_covariations_infer_causation_strength"
      ],
      clinical: [
        "parkinsons_impaired_inductive_dopamine_depletion_feedback_learning_prediction",
        "schizophrenia_altered_inference_delusions_over_weighted_priors_hallucinations_PE",
        "autism_weak_prior_bias_pellicano_burr_2012_under_weighted_over_rely_sensory",
        "anxiety_PTSD_overgeneralization_threat_conditioned_fear_safe_stimuli_extinction"
      ],
      interventions: [
        "CBM_cognitive_bias_modification_reduce_threat_generalization_anxiety",
        "statistical_training_improve_inductive_sample_size_base_rates",
        "dopaminergic_medication_improve_learning_parkinsons",
        "analogical_reasoning_training_transfer_learning"
      ]
    }
  )

  defresonance(:inductive_reasoning,
    influences: [
      # Inductive → prediction (immediate)
      {:prediction, 0.9, delay: 0},
      # Inductive → pattern recognition (immediate)
      {:pattern_recognition, 0.8, delay: 0},
      # Inductive → causal reasoning (30s)
      {:causal_reasoning, 0.7, delay: 30},
      # Inductive → deductive reasoning (60s)
      {:deductive_reasoning, 0.6, delay: 60}
    ]
  )

  defmodality(:analogical_reasoning,
    layer: :l10_epistemic,
    name: "Analogical Reasoning (Relational Mapping)",
    description: """
    Ability to transfer knowledge via structural similarity, relational mapping.
    Range: 0.0 (no analogical transfer) to 1.0 (perfect relational mapping).

    **Analogy Theory** (Gentner, 1983; Holyoak & Thagard, 1995):

    - **Structural Similarity**: Map relations, not surface features
      - "Atom is to nucleus as solar system is to sun" (relational structure)
    - **Relational Mapping**: Transfer knowledge structure from source to target
    - **Structure Mapping Theory** (Gentner, 1983):
      - **Alignment**: Match corresponding elements (one-to-one mapping)
      - **Inference**: Transfer unmapped source features to target
      - **Evaluation**: Assess goodness of mapping (systematicity, structural consistency)

    **Types of Analogies**:

    1. **Proportional Analogies**: A:B :: C:D
       - "Puppy:Dog :: Kitten:Cat"
       - Ravens matrices: Visual analogies

    2. **Problem-Solving Analogies**: Transfer solution from source to target
       - Duncker's radiation problem → fortress problem
       - Gick & Holyoak (1980): Spontaneous transfer <30%, with hint ~75%

    3. **Conceptual Metaphors**: Abstract domains via concrete (Lakoff & Johnson, 1980)
       - "Argument is war" (attack positions, defend claims)

    **Neural Architecture** (Green et al., 2006; Krawczyk, 2012):

    - **Rostrolateral PFC (rlPFC)**: BA 10 - Relational integration hub
      - Integrate first-order relations into second-order relations
      - Higher relational complexity → greater rlPFC activation
      - Damage → impaired analogical reasoning

    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Working memory for relations
      - Maintain source and target representations
      - Rule abstraction

    - **Left Parietal Cortex**: BA 39/40 - Semantic retrieval
      - Angular gyrus: Conceptual integration
      - Retrieve source analogs from memory

    - **Anterior Temporal Lobe (ATL)**: Semantic hub
      - Conceptual knowledge for analogical mapping

    **Relational Complexity**:

    - **0-order**: No relations (individual objects)
    - **1st-order**: Binary relations (A > B)
    - **2nd-order**: Relations between relations ((A > B) same as (C > D))
    - **Higher-order**: n-ary relations
    - Complexity → rlPFC activation, working memory load

    **Neurotransmitter Systems**:

    - **Dopamine**: Cognitive flexibility, relational reasoning
      - dlPFC/rlPFC dopamine → analogical ability
      - COMT Val158Met: Met (high PFC DA) → better analogical reasoning

    - **Acetylcholine**: Attention, semantic retrieval

    **Measurement**:

    1. **Proportional Analogies**: A:B :: C:?
       - Verbal: "Puppy:Dog :: Kitten:?"
       - Geometric: Ravens Progressive Matrices

    2. **Scene Analogies**: Map relations between complex scenes
       - Measure mapping accuracy, inference generation

    3. **Problem-Solving Transfer**: Source problem → Target problem
       - Duncker radiation → Fortress problem
       - Measure spontaneous transfer rate

    4. **Remote Associates Test (RAT)**: Find common associate
       - "Cottage, Swiss, Cake" → "Cheese" (conceptual combination)

    **Individual Differences**:

    - **High analogical**: Scientists, mathematicians, inventors, high IQ
    - **Low analogical**: Frontal lesions, low working memory, children (develop with age)
    - **Relational vs Featural**: Children focus on surface features, adults on relations

    **Clinical Relevance**:

    - **Frontal Lesions**: Impaired analogical reasoning
      - rlPFC damage → can't integrate higher-order relations
      - Concrete thinking, literal interpretation

    - **Autism**: Altered analogical reasoning
      - Weak central coherence → focus on details, miss relational structure
      - Difficulty with metaphors (literal interpretation)

    - **Schizophrenia**: Disorganized analogical reasoning
      - Loose associations, over-inclusive thinking
      - Bizarre analogies (e.g., "How are apple and banana alike?" → "Both have skin and Satan eats them")

    - **Aging**: ↓ analogical reasoning (prefrontal decline)
      - Reduced working memory → difficulty maintaining relations

    **Interventions**:

    - **Analogical Training**: Practice relational mapping
      - Improves transfer, generalization
    - **Worked Examples**: Show solution steps → facilitate analogical transfer
    - **Schema Induction**: Abstract principles from multiple examples
    - **Comparison**: Compare cases → highlight relational structure

    **Decay** (60 min): Analogical mappings decay with time, interference.
    Source analog fades from working memory. Restored by retrieval cues, re-exposure.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 60 minutes (moderate decay)
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["analogical_reasoning", "relational_mapping", "rlPFC", "transfer"],
    metadata: %{
      category: "reasoning",
      brain_regions: [
        "rlPFC_BA10_rostrolateral_relational_integration_hub_first_second_order_complexity",
        "dlPFC_BA9_46_working_memory_relations_maintain_source_target_rule_abstraction",
        "left_parietal_BA39_40_semantic_retrieval_angular_gyrus_conceptual_integration",
        "ATL_anterior_temporal_lobe_semantic_hub_conceptual_knowledge"
      ],
      neurotransmitters: [
        "dopamine_cognitive_flexibility_relational_reasoning_dlPFC_rlPFC_COMT_Met_high_PFC_better",
        "acetylcholine_attention_semantic_retrieval"
      ],
      analogy_theory: [
        "gentner_1983_holyoak_thagard_1995_structural_similarity_relations_not_surface",
        "relational_mapping_transfer_knowledge_structure_source_target",
        "structure_mapping_alignment_inference_evaluation_systematicity"
      ],
      types_analogies: [
        "proportional_A_B_C_D_puppy_dog_kitten_cat_ravens",
        "problem_solving_duncker_radiation_fortress_gick_holyoak_1980_30_hint_75",
        "conceptual_metaphors_abstract_concrete_lakoff_johnson_1980_argument_war"
      ],
      relational_complexity: [
        "0_order_no_relations_individual_objects",
        "1st_order_binary_relations_A_greater_B",
        "2nd_order_relations_between_relations_A_B_same_C_D",
        "higher_order_n_ary_complexity_rlPFC_WM_load"
      ],
      measurement: [
        "proportional_analogies_A_B_C_verbal_puppy_geometric_ravens",
        "scene_analogies_complex_mapping_accuracy_inference",
        "problem_solving_transfer_duncker_radiation_fortress_spontaneous",
        "RAT_remote_associates_test_cottage_swiss_cake_cheese"
      ],
      clinical: [
        "frontal_lesions_impaired_analogical_rlPFC_higher_order_concrete_literal",
        "autism_altered_weak_central_coherence_details_relational_metaphors_literal",
        "schizophrenia_disorganized_loose_associations_over_inclusive_bizarre",
        "aging_decrease_prefrontal_decline_reduced_WM_maintaining_relations"
      ],
      interventions: [
        "analogical_training_practice_relational_mapping_transfer_generalization",
        "worked_examples_show_solution_steps_facilitate_transfer",
        "schema_induction_abstract_principles_multiple_examples",
        "comparison_compare_cases_highlight_relational_structure"
      ]
    }
  )

  defresonance(:analogical_reasoning,
    influences: [
      # Analogical → problem solving (immediate)
      {:problem_solving, 0.9, delay: 0},
      # Analogical → inductive reasoning (immediate)
      {:inductive_reasoning, 0.8, delay: 0},
      # Analogical → creative thinking (30s)
      {:creative_thinking, 0.7, delay: 30},
      # Analogical → conceptual understanding (60s)
      {:conceptual_understanding, 0.6, delay: 60}
    ]
  )

  # ==========================================================================
  # METACOGNITION MODALITIES
  # ==========================================================================

  defmodality(:metacognitive_monitoring,
    layer: :l10_epistemic,
    name: "Metacognitive Monitoring (Self-Assessment)",
    description: """
    Ability to monitor and assess one's own cognitive processes and knowledge states.
    Range: 0.0 (no self-monitoring) to 1.0 (perfect metacognitive awareness).

    **Metacognition Framework** (Flavell, 1979; Nelson & Narens, 1990):

    - **Metacognitive Knowledge**: Knowledge about cognition
      - Person variables: "I'm good at math, bad at memorizing"
      - Task variables: "This problem is hard"
      - Strategy variables: "Rehearsal helps memorization"
    - **Metacognitive Monitoring**: Assess cognitive states
      - Feeling of Knowing (FOK): "I don't recall, but I'd recognize it"
      - Judgment of Learning (JOL): "I've learned this well"
      - Confidence judgments: "I'm 80% confident"
    - **Metacognitive Control**: Regulate cognition based on monitoring
      - Strategy selection, effort allocation, time allocation

    **Neural Architecture** (Fleming & Dolan, 2012; Shimamura, 2000):

    - **Frontopolar Cortex (FPC)**: BA 10 - Metacognitive hub
      - Medial BA 10: Self-referential processing, introspection
      - Lateral BA 10: Cognitive branching, multi-tasking
      - Gray matter volume → metacognitive sensitivity (Fleming et al., 2010)
      - White matter (FPC-PFC) → metacognitive ability

    - **Anterior Cingulate Cortex (ACC)**: Error monitoring, conflict detection
      - Error-related negativity (ERN): ERP component for error detection
      - Performance monitoring, adjustments

    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Cognitive control
      - Strategy selection based on monitoring
      - Working memory for metacognitive states

    - **Posterior Medial Cortex**: Self-related processing
      - Precuneus, posterior cingulate cortex (PCC)

    **Metacognitive Judgments**:

    1. **Ease of Learning (EOL)**: Before learning, predict difficulty
    2. **Judgment of Learning (JOL)**: After study, predict future recall
       - Immediate JOL: Less accurate (illusion of knowing)
       - Delayed JOL: More accurate (forget cues)
    3. **Feeling of Knowing (FOK)**: Can't recall, but predict recognition
       - FOK accuracy: Gamma correlation (FOK vs actual recognition)
    4. **Confidence judgment**: After retrieval, confidence in correctness

    **Neurotransmitter Systems**:

    - **Dopamine**: Confidence, monitoring sensitivity
      - High DA → overconfidence
      - Low DA (Parkinson's) → poor monitoring, indecisiveness

    - **Norepinephrine**: Arousal, error detection
      - LC-NE → ERN amplitude (error monitoring)

    **Measurement**:

    1. **Feeling of Knowing (FOK)** (Hart, 1965):
       - Recall attempt (fail) → FOK rating (0-100%) → Recognition test
       - FOK accuracy: Gamma correlation

    2. **Judgment of Learning (JOL)** (Koriat, 1997):
       - Study items → JOL rating → Recall test
       - JOL accuracy: Calibration, resolution

    3. **Confidence Ratings**: After decision/retrieval, rate confidence
       - Metacognitive sensitivity: Type-2 ROC, meta-d'

    4. **Metacognitive Awareness Inventory (MAI)** (Schraw & Dennison, 1994):
       - Self-report: Knowledge of cognition, regulation of cognition

    **Individual Differences**:

    - **High monitoring**: Experts, older adults (compensate for memory decline)
    - **Low monitoring**: Children (develop with age), frontal lesions, dementia
    - **Illusion of competence**: Dunning-Kruger effect (low competence → overestimate)

    **Clinical Relevance**:

    - **Anosognosia**: Lack of insight into deficits
      - Frontal lesions, dementia, schizophrenia
      - No awareness of memory loss, paralysis, delusions

    - **Schizophrenia**: Impaired metacognitive monitoring
      - Low metacognitive sensitivity (meta-d')
      - Poor insight into symptoms (anosognosia for mental illness)
      - Metacognitive training (MCT) → ↑ insight, ↓ symptoms

    - **ADHD**: Poor metacognitive monitoring
      - Difficulty monitoring attention, performance
      - Time monitoring deficits

    - **Alzheimer's Disease**: Progressive loss of monitoring
      - Early: Preserved (compensate)
      - Late: Anosognosia (no awareness of deficits)

    **Interventions**:

    - **Metacognitive Training**: Practice monitoring, calibration
      - Self-testing, confidence ratings, feedback
    - **Metacognitive Therapy**: For anxiety, depression
      - Monitor and challenge metacognitive beliefs
    - **Prompts**: "How confident are you?" → increase monitoring
    - **Delayed JOL**: More accurate than immediate JOL

    **Decay** (90 min): Metacognitive monitoring stable long-term but degrades with fatigue, distraction.
    Restored by rest, metacognitive prompts, reflection.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 90 minutes (slow decay, relatively stable)
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["metacognitive_monitoring", "self_assessment", "FOK", "JOL"],
    metadata: %{
      category: "metacognition",
      brain_regions: [
        "FPC_BA10_frontopolar_metacognitive_hub_medial_self_referential_lateral_branching_fleming_2010",
        "ACC_anterior_cingulate_error_monitoring_conflict_ERN_performance_adjustments",
        "dlPFC_BA9_46_cognitive_control_strategy_selection_WM_metacognitive_states",
        "posterior_medial_cortex_self_related_precuneus_PCC"
      ],
      neurotransmitters: [
        "dopamine_confidence_monitoring_sensitivity_high_overconfidence_low_parkinsons_poor_indecisiveness",
        "norepinephrine_arousal_error_detection_LC_NE_ERN_amplitude"
      ],
      metacognition_framework: [
        "flavell_1979_nelson_narens_1990_knowledge_monitoring_control",
        "metacognitive_knowledge_person_task_strategy_variables",
        "metacognitive_monitoring_FOK_JOL_confidence_assess_states",
        "metacognitive_control_strategy_effort_time_allocation_regulate"
      ],
      metacognitive_judgments: [
        "EOL_ease_learning_before_predict_difficulty",
        "JOL_judgment_learning_after_study_predict_recall_immediate_less_delayed_more",
        "FOK_feeling_knowing_cant_recall_predict_recognition_gamma",
        "confidence_judgment_after_retrieval_correctness"
      ],
      measurement: [
        "FOK_feeling_knowing_hart_1965_recall_fail_FOK_recognition_gamma",
        "JOL_judgment_learning_koriat_1997_study_JOL_recall_calibration_resolution",
        "confidence_ratings_after_decision_type_2_ROC_meta_d",
        "MAI_metacognitive_awareness_inventory_schraw_dennison_1994_knowledge_regulation"
      ],
      clinical: [
        "anosognosia_lack_insight_deficits_frontal_lesions_dementia_schizophrenia_memory_paralysis_delusions",
        "schizophrenia_impaired_monitoring_low_meta_d_poor_insight_MCT",
        "ADHD_poor_monitoring_attention_performance_time_deficits",
        "alzheimers_progressive_loss_early_preserved_late_anosognosia"
      ],
      interventions: [
        "metacognitive_training_practice_monitoring_calibration_self_testing_confidence_feedback",
        "metacognitive_therapy_anxiety_depression_monitor_challenge_beliefs",
        "prompts_how_confident_increase_monitoring",
        "delayed_JOL_more_accurate_immediate"
      ]
    }
  )

  defresonance(:metacognitive_monitoring,
    influences: [
      # Metacognitive monitoring → epistemic awareness (immediate)
      {:epistemic_awareness, 0.9, delay: 0},
      # Metacognitive monitoring → certainty judgment (immediate)
      {:certainty_judgment, 0.8, delay: 0},
      # Metacognitive monitoring → cognitive flexibility (30s)
      {:cognitive_flexibility, 0.7, delay: 30},
      # Metacognitive monitoring → strategy selection (60s)
      {:strategy_selection, 0.7, delay: 60},
      # Metacognitive monitoring → learning (60s)
      {:learning, 0.6, delay: 60}
    ]
  )

  defmodality(:cognitive_flexibility,
    layer: :l10_epistemic,
    name: "Cognitive Flexibility (Mental Set Shifting)",
    description: """
    Ability to shift between tasks, strategies, or mental sets; adapt to changing rules.
    Range: 0.0 (complete rigidity) to 1.0 (perfect flexibility and adaptation).

    **Cognitive Flexibility** (Diamond, 2013; Miyake et al., 2000):

    - **Task Switching**: Shift between different tasks/rules
      - Switch cost: RT(switch trial) - RT(repeat trial) = 100-200ms
      - Mixing cost: RT(mixed block) - RT(pure block) = 50-100ms
    - **Mental Set Shifting**: Abandon old strategy, adopt new strategy
      - Wisconsin Card Sorting Test (WCST): Shift sorting rules (color → shape)
    - **Attentional Flexibility**: Shift attention between features, locations
    - **Response Inhibition**: Suppress prepotent response (Stroop, Go/No-Go)

    **Neural Architecture** (Monsell, 2003; Dove et al., 2000):

    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Task-set maintenance, switching
      - Maintain current task rules
      - Switch to new task rules
      - Lesions → perseveration (WCST errors)

    - **Anterior Cingulate Cortex (ACC)**: Conflict monitoring, switch detection
      - Detect need to switch (conflict signal)
      - Task-switching paradigm → ACC activation

    - **Inferior Frontal Junction (IFJ)**: Task-set reconfiguration
      - BA 44/6: Update task rules during switch

    - **Parietal Cortex**: Attentional shifting
      - Intraparietal sulcus (IPS): Spatial attention shifts

    - **Basal Ganglia (Striatum)**: Procedural switching, habit override
      - Dorsal striatum: Switch between S-R mappings

    **Switch Costs**:

    - **Switch Cost**: RT increase on switch trials (~100-200ms)
      - Reconfiguration: Update task set
      - Interference: Residual activation from previous task
    - **Mixing Cost**: RT increase in mixed blocks (even on repeat trials)
      - Maintain multiple task sets simultaneously
    - **Preparation Effect**: Longer cue-stimulus interval → reduced switch cost
      - Advance preparation reduces but doesn't eliminate switch cost

    **Neurotransmitter Systems**:

    - **Dopamine**: Cognitive flexibility, updating
      - D2 receptors (striatum): Switch between task sets
      - High DA → better flexibility
      - Low DA (Parkinson's) → perseveration, rigidity

    - **Norepinephrine**: Attentional shifting, exploitation-exploration
      - LC-NE: Shift from exploitation (focused) to exploration (flexible)

    **Measurement**:

    1. **Wisconsin Card Sorting Test (WCST)**:
       - Sort cards by rule (color, shape, number)
       - Rule changes after 10 correct (not told)
       - Measure perseverative errors (continue old rule)

    2. **Task-Switching Paradigm** (Rogers & Monsell, 1995):
       - Alternate between tasks (e.g., odd/even vs high/low)
       - Measure switch cost, mixing cost

    3. **Stroop Task**: Inhibit prepotent response (word reading)
       - "RED" in blue ink → say "blue" (inhibit "red")

    4. **Trail Making Test (TMT)**:
       - TMT-A: Connect numbers (1-2-3...)
       - TMT-B: Alternate numbers and letters (1-A-2-B...)
       - TMT-B - TMT-A = switching cost

    **Individual Differences**:

    - **High flexibility**: Creative individuals, high IQ, bilingual advantage
    - **Low flexibility**: Aging, frontal lesions, Parkinson's, autism, ADHD
    - **Bilingualism**: Enhanced cognitive flexibility (language switching practice)

    **Clinical Relevance**:

    - **Parkinson's Disease**: Impaired cognitive flexibility
      - Dopamine depletion → perseveration, rigidity
      - WCST: Perseverative errors (can't shift rule)

    - **Autism Spectrum Disorder**: Cognitive inflexibility
      - Repetitive behaviors, resistance to change
      - WCST: Perseverative errors
      - Executive function deficits (prefrontal)

    - **ADHD**: Impaired task switching
      - High switch cost, poor inhibition (Stroop)
      - Difficulty adapting to rule changes

    - **Aging**: ↓ cognitive flexibility (prefrontal decline)
      - Increased switch cost, mixing cost
      - Perseveration on WCST

    - **Frontal Lesions**: Severe inflexibility
      - Perseveration, stimulus-bound behavior
      - Luria's fist-edge-palm test: Can't switch motor sequences

    **Interventions**:

    - **Task-Switching Training**: Practice switching → ↓ switch cost
      - Transfer to untrained tasks (controversial)
    - **Cognitive Flexibility Training**: Multiple strategies, perspective-taking
    - **Physical Exercise**: ↑ PFC function → ↑ flexibility (aerobic)
    - **Mindfulness**: ↑ attentional flexibility, ↓ perseveration

    **Decay** (45 min): Cognitive flexibility degrades with fatigue, stress, working memory load.
    Rigidity increases. Restored by rest, reduced load, novelty.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 45 minutes (moderate decay with fatigue)
    decay_params: %{half_life: 2700},
    unit: "normalized",
    tags: ["cognitive_flexibility", "task_switching", "WCST", "dlPFC"],
    metadata: %{
      category: "metacognition",
      brain_regions: [
        "dlPFC_BA9_46_task_set_maintenance_switching_maintain_rules_lesions_perseveration_WCST",
        "ACC_anterior_cingulate_conflict_monitoring_switch_detection_need_conflict_signal",
        "IFJ_inferior_frontal_junction_BA44_6_task_set_reconfiguration_update_rules",
        "parietal_cortex_IPS_attentional_shifting_spatial_attention",
        "basal_ganglia_striatum_dorsal_procedural_switching_habit_override_SR"
      ],
      neurotransmitters: [
        "dopamine_cognitive_flexibility_updating_D2_striatum_switch_high_better_low_parkinsons_perseveration",
        "norepinephrine_attentional_shifting_exploitation_exploration_LC_NE_focused_flexible"
      ],
      cognitive_flexibility: [
        "diamond_2013_miyake_2000_task_switching_mental_set_shifting_attentional_response_inhibition",
        "switch_cost_RT_switch_repeat_100_200ms_reconfiguration_interference",
        "mixing_cost_RT_mixed_pure_50_100ms_maintain_multiple_task_sets",
        "preparation_effect_longer_cue_stimulus_reduced_switch_cost"
      ],
      switch_costs: [
        "switch_cost_RT_increase_switch_trials_100_200ms_reconfiguration_update_interference_residual",
        "mixing_cost_RT_increase_mixed_blocks_repeat_trials_maintain_multiple_simultaneous",
        "preparation_effect_longer_cue_stimulus_interval_reduced_doesnt_eliminate"
      ],
      measurement: [
        "WCST_wisconsin_card_sorting_sort_color_shape_number_rule_changes_10_perseverative_errors",
        "task_switching_paradigm_rogers_monsell_1995_alternate_odd_even_high_low_switch_mixing_cost",
        "stroop_task_inhibit_prepotent_word_reading_RED_blue_ink_say_blue",
        "TMT_trail_making_test_A_numbers_B_alternate_numbers_letters_TMT_B_A"
      ],
      clinical: [
        "parkinsons_impaired_flexibility_dopamine_depletion_perseveration_rigidity_WCST_errors",
        "autism_cognitive_inflexibility_repetitive_behaviors_resistance_change_WCST_perseverative_executive",
        "ADHD_impaired_task_switching_high_switch_cost_poor_inhibition_stroop_rule_changes",
        "aging_decrease_flexibility_prefrontal_decline_switch_mixing_cost_perseveration_WCST",
        "frontal_lesions_severe_inflexibility_perseveration_stimulus_bound_luria_fist_edge_palm"
      ],
      interventions: [
        "task_switching_training_practice_switching_decrease_switch_cost_transfer_controversial",
        "cognitive_flexibility_training_multiple_strategies_perspective_taking",
        "physical_exercise_PFC_function_flexibility_aerobic",
        "mindfulness_attentional_flexibility_decrease_perseveration"
      ]
    }
  )

  defresonance(:cognitive_flexibility,
    influences: [
      # Cognitive flexibility → problem solving (immediate)
      {:problem_solving, 0.8, delay: 0},
      # Cognitive flexibility → attentional control (immediate)
      {:attentional_control, 0.8, delay: 0},
      # Cognitive flexibility → creative thinking (30s)
      {:creative_thinking, 0.7, delay: 30},
      # Cognitive flexibility → strategy selection (30s)
      {:strategy_selection, 0.7, delay: 30},
      # Cognitive flexibility → learning (60s)
      {:learning, 0.6, delay: 60}
    ]
  )
end
