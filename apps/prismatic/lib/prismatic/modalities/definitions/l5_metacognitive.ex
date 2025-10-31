defmodule Prismatic.Modalities.Definitions.L5Metacognitive do
  @moduledoc """
  Layer 5: Meta-cognitive Modalities (10 modalities)

  Self-awareness, introspection, self-monitoring, and self-regulation states that
  enable agents to reflect on their own cognitive processes. These modalities
  represent "thinking about thinking" - the executive control layer that monitors
  and regulates cognitive, emotional, and behavioral states.

  ## Theoretical Foundations

  - **Metacognitive Monitoring & Control** (Nelson & Narens, 1990) - Two-level model
  - **Self-Awareness Theory** (Duval & Wicklund, 1972) - Objective self-awareness
  - **Mindfulness** (Kabat-Zinn, 1990; Bishop et al., 2004) - Present-moment awareness
  - **Executive Function Theory** (Miyake et al., 2000) - Inhibition, shifting, updating
  - **Self-Determination Theory** (Deci & Ryan, 2000) - Autonomy, competence, relatedness
  - **Flow Theory** (Csikszentmihalyi, 1990) - Optimal experience and self-monitoring

  ## Categories

  - **Self-Awareness**: self_awareness_level, introspective_depth, body_awareness
  - **Monitoring**: performance_monitoring, error_awareness, progress_tracking
  - **Regulation**: self_regulation_capacity, cognitive_control, emotional_regulation
  - **Perspective**: perspective_taking_ability

  ## Typical Decay

  Meta-cognitive modalities use exponential decay with half-lives ranging from
  10 minutes (error awareness) to 2 hours (self-regulation capacity). These are
  relatively stable states that persist across contexts but require conscious effort.

  ## Resonance Patterns

  Meta-cognitive modalities bidirectionally influence:
  - L3 Cognitive (attention control, working memory, cognitive load)
  - L2 Affective (emotion regulation, stress modulation)
  - L4 Social (empathy, theory of mind, communication)
  - L6 Motivational (goal clarity, intrinsic motivation)

  ## Clinical & Research Relevance

  - **ADHD** - Impaired metacognitive monitoring and self-regulation
  - **Depression** - Excessive rumination (maladaptive metacognition)
  - **Anxiety Disorders** - Hypervigilant monitoring, catastrophic interpretation
  - **Autism Spectrum** - Reduced self-awareness, alexithymia
  - **Mindfulness-Based Interventions** - Enhance metacognitive awareness
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # SELF-AWARENESS MODALITIES
  # ==========================================================================

  defmodality(:self_awareness_level,
    layer: :l5_metacognitive,
    name: "Self-Awareness Level",
    description: """
    Degree of conscious awareness of one's own mental states, emotions, and behaviors.
    Range: 0.0 (no self-awareness/unconscious) to 1.0 (complete self-transparency).

    **Neural Architecture** (Damasio, 1999; Craig, 2009):
    - **Cortical Midline Structures (CMS)**: BA 9/10/32 (mPFC), BA 23/31 (PCC/precuneus)
    - **Default Mode Network (DMN)**: mPFC, PCC, angular gyrus, hippocampus
    - **Insula**: Right anterior insula (interoceptive awareness, subjective feelings)
    - **Temporoparietal Junction (TPJ)**: BA 39/40 (self-other distinction)

    **Neurotransmitter Systems**:
    - **Serotonin (5-HT)**: Modulates self-referential processing (SSRI effects)
    - **Dopamine (DA)**: Salience of self-related information
    - **Acetylcholine (ACh)**: Attention to internal vs external stimuli

    **EEG Signatures**:
    - **Theta (4-8 Hz)**: Frontal midline theta during self-reflection
    - **Alpha (8-12 Hz)**: Posterior alpha during introspection
    - **Gamma (30-100 Hz)**: mPFC-PCC coherence during self-awareness

    **fMRI Patterns**:
    - **High self-awareness**: ↑ mPFC, ↑ PCC, ↑ insula, ↑ DMN connectivity
    - **Low self-awareness**: ↑ lateral PFC, ↑ parietal cortex (external focus)
    - **Self-referential processing**: mPFC activation to "Does this describe you?"

    **Computational Models**:
    - **Global Workspace Theory** (Baars, 1988): Consciousness as global broadcast
    - **Predictive Processing** (Friston, 2010): Self as generative model
    - **Integrated Information Theory** (Tononi, 2008): φ (phi) measure of consciousness

    **Genetic Factors**:
    - **OXTR** (oxytocin receptor): rs53576 polymorphism affects self-awareness
    - **DRD4** (dopamine D4 receptor): 7R allele associated with self-reflection
    - **5-HTTLPR** (serotonin transporter): Short allele → enhanced self-focus

    **Measurement**:
    - **Self-Consciousness Scale** (Fenigstein et al., 1975): Private vs public
    - **Self-Reflection and Insight Scale (SRIS)**: Self-reflection, insight subscales
    - **fMRI self-referential task**: mPFC response to trait adjectives ("Does this describe you?")
    - **Heartbeat detection**: Interoceptive accuracy (Schandry task)

    **Development**: Emerges ~18 months (mirror self-recognition), matures through adolescence
    as PFC develops. Frontal lobe maturation continues to age 25.

    **Individual Differences**:
    - **High**: Meditation practitioners, psychotherapy patients, highly introspective
    - **Low**: Alexithymia, dissociation, flow states, autism spectrum, psychopathy

    **Interventions**:
    - **Mindfulness meditation**: ↑ insula, ↑ mPFC thickness (8 weeks)
    - **Psychotherapy**: Enhances self-awareness and insight
    - **Psychedelics** (psilocybin): Temporarily ↑ self-awareness, ↓ DMN activity

    **Decay** (90 min): Self-awareness fluctuates with context. Enhanced by: mirrors,
    cameras, audience, meditation, psychotherapy. Reduced by: alcohol, flow states,
    absorption, dissociation, external task demands.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 90 minutes
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["self_awareness", "introspection", "mPFC", "default_mode_network"],
    metadata: %{
      category: "self_awareness",
      brain_regions: ["mPFC_BA9_10", "PCC_BA23_31", "right_anterior_insula", "TPJ_BA39_40"],
      networks: ["default_mode_network", "salience_network"],
      neurotransmitters: ["serotonin", "dopamine", "acetylcholine"],
      eeg: ["frontal_midline_theta", "posterior_alpha", "mPFC_PCC_gamma_coherence"],
      genetic: ["OXTR_rs53576", "DRD4_7R", "5_HTTLPR"],
      measurement: [
        "self_consciousness_scale",
        "sris",
        "fmri_self_referential",
        "schandry_heartbeat"
      ],
      theory: ["duval_wicklund_1972", "global_workspace", "predictive_processing"],
      interventions: ["mindfulness_meditation", "psychotherapy", "psychedelics"],
      clinical_relevance: ["alexithymia", "dissociation", "asd", "psychopathy"]
    }
  )

  defresonance(:self_awareness_level,
    influences: [
      # Awareness → introspection
      {:introspective_depth, 0.7, delay: 0},
      # Awareness → regulation (1 min)
      {:self_regulation_capacity, 0.6, delay: 60},
      # Awareness → emotion clarity (L2)
      {:emotional_clarity, 0.5, delay: 30},
      # Awareness → rumination (when excessive)
      {:rumination, 0.3, delay: 120},
      # Awareness ↔ mindfulness
      {:mindfulness, 0.8, delay: 30}
    ]
  )

  defmodality(:introspective_depth,
    layer: :l5_metacognitive,
    name: "Introspective Depth",
    description: """
    Degree of deep self-examination and reflection on internal experiences.
    Range: 0.0 (no introspection/external focus) to 1.0 (profound self-inquiry).

    **Neural Basis** (Christoff et al., 2009; Andrews-Hanna et al., 2010):
    - **Dorsomedial PFC (dmPFC)**: BA 8/9 - Deep self-reflection, abstract self-knowledge
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Self-relevance, personal meaning
    - **Posterior Cingulate Cortex (PCC)**: BA 23/31 - Autobiographical memory retrieval
    - **Precuneus**: BA 7 - First-person perspective, mental imagery

    **Introspection Paradox** (Nisbett & Wilson, 1977; Schwitzgebel, 2008):
    - **Accurate for**: Current phenomenology (pain, emotion, thoughts)
    - **Inaccurate for**: Causal explanations ("why did I do that?")
    - **Confabulation**: We generate plausible but false explanations
    - **Adaptive unconscious** (Wilson, 2002): Most cognition is inaccessible

    **Methods of Introspection**:
    - **Analytical**: Logical examination (philosophy, psychotherapy)
    - **Experiential**: Direct observation (vipassana, focusing)
    - **Narrative**: Story-telling (life review, journaling)

    **Neurotransmitter Effects**:
    - **Serotonin**: SSRIs enhance introspection (therapeutic mechanism?)
    - **Psilocybin**: Profound introspective insights (5-HT2A agonist)
    - **Norepinephrine**: Arousal modulates introspective access

    **fMRI Studies**:
    - **Introspection > External**: ↑ dmPFC, ↑ PCC, ↓ dlPFC, ↓ parietal
    - **Depth**: Correlates with dmPFC thickness, PCC-hippocampus connectivity
    - **Network**: DMN activation (anticorrelated with task-positive network)

    **Individual Differences**:
    - **High**: Philosophers, poets, psychotherapy patients, meditators
    - **Low**: Alexithymia (can't describe feelings), action-oriented personalities
    - **Optimal**: Moderate (inverted-U) - too much → rumination, too little → unreflective

    **Benefits**:
    - **Positive**: Self-understanding, insight, wisdom, meaning-making
    - **Negative**: Rumination, paralysis by analysis, navel-gazing, solipsism

    **Self-Reflection vs Rumination** (Trapnell & Campbell, 1999):
    - **Self-reflection**: Curious, growth-oriented ("Why did that happen?")
    - **Rumination**: Anxious, threat-focused ("Why me?")

    **Measurement**:
    - **SRIS**: Self-Reflection subscale (introspective curiosity)
    - **Private Self-Consciousness**: Focus on internal states
    - **Mindfulness**: Observing subscale (nonjudgmental awareness)

    **Training**:
    - **Meditation**: Vipassana (insight meditation), body scan
    - **Psychotherapy**: Psychodynamic, humanistic (focusing)
    - **Journaling**: Structured self-reflection prompts

    **Decay** (60 min): Introspection is effortful and time-limited.
    Requires cognitive resources, motivation, and freedom from external demands.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 60 minutes
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["introspection", "self_examination", "insight", "dmPFC"],
    metadata: %{
      category: "self_awareness",
      brain_regions: ["dmPFC_BA8_9", "vmPFC_BA10_11", "PCC_BA23_31", "precuneus_BA7"],
      networks: ["default_mode_network"],
      neurotransmitters: ["serotonin", "psilocybin", "norepinephrine"],
      accuracy_paradox: "nisbett_wilson_1977",
      methods: ["analytical", "experiential", "narrative"],
      optimal_level: "moderate_inverted_U",
      measurement: ["sris_self_reflection", "private_self_consciousness", "mindful_observing"],
      training: ["vipassana_meditation", "psychodynamic_therapy", "journaling"],
      self_reflection_vs_rumination: "trapnell_campbell_1999"
    }
  )

  defresonance(:introspective_depth,
    influences: [
      # Introspection ← awareness
      {:self_awareness_level, 0.6, delay: 0},
      # Introspection → insight (5 min)
      {:insight_readiness, 0.5, delay: 300},
      # Introspection → rumination risk (3 min)
      {:rumination, 0.4, delay: 180},
      # Introspection → wisdom (10 min, L11)
      {:wisdom, 0.5, delay: 600},
      # Introspection → load (effortful)
      {:cognitive_load, 0.3, delay: 0}
    ]
  )

  defmodality(:body_awareness,
    layer: :l5_metacognitive,
    name: "Body Awareness (Interoception)",
    description: """
    Conscious awareness of internal bodily sensations (heartbeat, breathing, hunger, tension).
    Range: 0.0 (alexisomia/body unawareness) to 1.0 (hypersensitive interoception).

    **Neural Architecture** (Craig, 2002, 2009; Seth, 2013):
    - **Primary Interoceptive Cortex**: Right anterior insula (Brodmann 13)
    - **Lamina I Pathway**: Spinothalamocortical tract (pain, temperature, itch, visceral)
    - **Posterior Insula**: Primary sensory representation
    - **Mid-Insula**: Integration and attention
    - **Anterior Insula**: Subjective feeling states, emotional awareness

    **Interoceptive Dimensions** (Garfinkel et al., 2015):
    - **Interoceptive Accuracy**: Objective performance (heartbeat detection)
    - **Interoceptive Sensibility**: Subjective confidence (self-reported)
    - **Interoceptive Awareness**: Metacognitive accuracy (confidence-performance match)

    **Interoceptive Signals**:
    - **Cardiac**: Heartbeat, heart rate variability, blood pressure
    - **Respiratory**: Breathing rate, depth, air hunger
    - **Gastrointestinal**: Hunger, fullness, nausea, gut feelings
    - **Thermoregulatory**: Body temperature, sweating
    - **Nociceptive**: Pain, itch, muscle tension
    - **Affective**: Arousal, valence (bodily emotion)

    **Neurotransmitter Systems**:
    - **Norepinephrine**: Enhances interoceptive signal salience
    - **Serotonin**: Modulates visceral sensitivity (IBS link)
    - **Neuropeptides**: Substance P (pain), CCK (satiety), oxytocin (social)

    **Measurement Methods**:
    - **Heartbeat Detection** (Schandry, 1981): Count heartbeats without pulse
    - **Heartbeat Discrimination**: Auditory tone vs heartbeat synchrony
    - **Water Load Test**: Gastric distension awareness
    - **MAIA** (Multidimensional Assessment of Interoceptive Awareness): 32-item self-report
    - **Skin conductance**: Arousal awareness

    **fMRI Correlates**:
    - **High interoception**: ↑ anterior insula, ↑ somatosensory, ↑ ACC
    - **Low interoception**: ↓ insula, ↑ alexithymia, ↓ emotional granularity

    **Genetic Factors**:
    - **COMT** (catechol-O-methyltransferase): Val158Met polymorphism affects pain sensitivity
    - **OPRM1** (μ-opioid receptor): Affects pain threshold and interoception
    - **5-HTT** (serotonin transporter): Affects visceral hypersensitivity

    **Clinical Extremes**:
    - **Low**: Alexithymia (TAS-20 >61), dissociation, eating disorders (anorexia), autism
    - **High**: Panic disorder, somatic symptom disorder, chronic pain, hypochondriasis

    **Optimal Level**: Moderate (inverted-U). Too low → disconnection, emotion blindness.
    Too high → hypochondriasis, body vigilance, somatic amplification.

    **Training**:
    - **Body scan meditation**: Systematic attention to body regions (Kabat-Zinn)
    - **Yoga**: Enhances proprioception and interoception
    - **Somatic therapies**: Hakomi, Sensorimotor Psychotherapy
    - **Biofeedback**: HRV training, skin conductance

    **Decay** (45 min): Body awareness fluctuates with attention to body.
    Enhanced by: meditation, yoga, exercise, illness, pain, hunger, arousal.
    Reduced by: distraction, dissociation, cognitive load, external focus.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 45 minutes
    decay_params: %{half_life: 2700},
    unit: "normalized",
    tags: ["interoception", "body_awareness", "insula", "lamina_I"],
    metadata: %{
      category: "self_awareness",
      brain_regions: ["right_anterior_insula_BA13", "mid_insula", "posterior_insula"],
      pathways: ["lamina_I_spinothalamocortical"],
      neurotransmitters: ["norepinephrine", "serotonin", "substance_P", "CCK", "oxytocin"],
      dimensions: ["accuracy", "sensibility", "awareness"],
      signals: [
        "cardiac",
        "respiratory",
        "gastrointestinal",
        "thermoregulatory",
        "nociceptive",
        "affective"
      ],
      measurement: [
        "schandry_heartbeat_detection",
        "heartbeat_discrimination",
        "maia",
        "water_load_test"
      ],
      genetic: ["COMT_Val158Met", "OPRM1", "5_HTT"],
      clinical_low: ["alexithymia_TAS20_gt61", "dissociation", "anorexia", "asd"],
      clinical_high: [
        "panic_disorder",
        "somatic_symptom_disorder",
        "chronic_pain",
        "hypochondriasis"
      ],
      optimal_level: "moderate_inverted_U",
      training: ["body_scan_meditation", "yoga", "somatic_psychotherapy", "hrv_biofeedback"],
      theory: ["craig_2002_interoception", "seth_2013_predictive_interoception"]
    }
  )

  defresonance(:body_awareness,
    influences: [
      # Body awareness → emotion clarity (30s)
      {:emotional_clarity, 0.6, delay: 30},
      # Body awareness → anxiety (when high)
      {:anxiety, 0.3, delay: 60},
      # Body awareness → stress perception
      {:stress_perception, 0.4, delay: 0},
      # Body awareness ↔ mindfulness
      {:mindfulness, 0.5, delay: 30},
      # Body awareness → discomfort perception
      {:physical_discomfort, 0.5, delay: 0}
    ]
  )

  # ==========================================================================
  # MONITORING MODALITIES
  # ==========================================================================

  defmodality(:performance_monitoring,
    layer: :l5_metacognitive,
    name: "Performance Monitoring",
    description: """
    Active tracking and evaluation of one's own performance relative to goals/standards.
    Range: 0.0 (no monitoring/unchecked) to 1.0 (hypervigilant self-monitoring).

    **Neural Architecture** (Ullsperger et al., 2014; Holroyd & Coles, 2002):
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Conflict detection, error monitoring
      - **Rostral ACC (rACC)**: Emotional conflict, motivation
      - **Dorsal ACC (dACC)**: Cognitive conflict, response competition
    - **Lateral PFC (lPFC)**: BA 9/46 - Performance evaluation, rule maintenance
    - **Medial Frontal Cortex**: BA 6/8 - Performance adjustments
    - **Basal Ganglia**: Dopaminergic prediction error signaling

    **Metacognitive Judgments** (Nelson & Narens, 1990):
    - **Prospective**: Ease-of-learning (EOL), feeling of knowing (FOK)
    - **Concurrent**: Judgment of learning (JOL), confidence ratings
    - **Retrospective**: Confidence in retrieved answers

    **EEG Signatures**:
    - **Error-Related Negativity (ERN/Ne)**: 50-100ms post-error, ACC source
      - Amplitude: Correlates with error detection sensitivity
      - Larger in anxiety/OCD (hypervigilant), smaller in ADHD/psychopathy
    - **Error Positivity (Pe)**: 200-500ms post-error, conscious error awareness
      - Amplitude: Correlates with subjective error awareness
      - Dissociation: ERN without Pe = unconscious error detection
    - **Feedback-Related Negativity (FRN)**: 250-350ms, reward prediction error
    - **Correct-Related Negativity (CRN)**: Similar to ERN but smaller

    **fMRI Pattern**:
    - **Error trials**: ↑ dACC, ↑ anterior insula, ↑ lPFC, ↑ basal ganglia
    - **High monitoring**: ↑ dACC, ↑ mPFC, ↑ rACC (anxious monitoring)
    - **Low monitoring**: ↓ ACC, ↓ error sensitivity (ADHD, psychopathy)

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Prediction error signaling (basal ganglia → ACC)
      - Phasic DA: Unexpected reward (positive prediction error)
      - DA dip: Omission of expected reward (negative prediction error)
    - **Norepinephrine (NE)**: Arousal, error salience (locus coeruleus → ACC)
    - **Serotonin (5-HT)**: Punishment sensitivity, behavioral inhibition

    **Computational Models**:
    - **Reinforcement Learning Theory** (Holroyd & Coles, 2002): ACC = RL critic
    - **Conflict Monitoring Theory** (Botvinick et al., 2001): ACC detects response conflict
    - **Predictive Coding** (Friston, 2010): ACC signals prediction errors

    **Metacognitive Accuracy** (Fleming & Lau, 2014):
    - **Type 1 performance**: Objective accuracy (d')
    - **Type 2 performance**: Metacognitive sensitivity (meta-d')
    - **Calibration**: Confidence-accuracy correspondence
    - **Neural**: Rostrolateral PFC (BA 10) - metacognitive sensitivity

    **Individual Differences**:
    - **High monitoring**: Anxiety, OCD (hypervigilance), perfectionism
    - **Low monitoring**: ADHD (inattention), psychopathy (lack of concern)
    - **Optimal**: Moderate (performance benefits without anxiety cost)

    **Development**: ERN emerges ~7 years, continues developing through adolescence
    as ACC and PFC mature.

    **Training**:
    - **Metacognitive training**: Confidence calibration exercises
    - **Mindfulness**: Non-judgmental monitoring (reduces anxious monitoring)
    - **Neurofeedback**: ERN modulation training

    **Decay** (30 min): Performance monitoring sustained during task engagement.
    Decays rapidly after task completion or disengagement. Vigilance decrement over time.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["performance_monitoring", "metacognition", "ACC", "ERN"],
    metadata: %{
      category: "monitoring",
      brain_regions: [
        "dACC_BA24_32",
        "rACC",
        "lPFC_BA9_46",
        "medial_frontal_BA6_8",
        "basal_ganglia"
      ],
      eeg_signatures: ["ERN_50_100ms", "Pe_200_500ms", "FRN_250_350ms", "CRN"],
      neurotransmitters: [
        "dopamine_prediction_error",
        "norepinephrine_arousal",
        "serotonin_punishment"
      ],
      judgments: ["ease_of_learning", "feeling_of_knowing", "judgment_of_learning", "confidence"],
      computational_models: [
        "reinforcement_learning_holroyd_2002",
        "conflict_monitoring_botvinick_2001",
        "predictive_coding"
      ],
      metacognitive_accuracy: ["type1_d_prime", "type2_meta_d_prime", "calibration", "rlPFC_BA10"],
      measurement: [
        "ERN_amplitude",
        "Pe_amplitude",
        "post_error_slowing",
        "confidence_accuracy_correlation"
      ],
      clinical_high: ["anxiety", "ocd_hypervigilance", "perfectionism"],
      clinical_low: ["adhd_inattention", "psychopathy", "anosognosia"],
      optimal_level: "moderate",
      training: ["metacognitive_calibration", "mindfulness", "ern_neurofeedback"],
      theory: ["nelson_narens_1990", "ullsperger_2014"]
    }
  )

  defresonance(:performance_monitoring,
    influences: [
      # Monitoring → error detection (immediate)
      {:error_awareness, 0.8, delay: 0},
      # Monitoring → control (30s)
      {:cognitive_control, 0.6, delay: 30},
      # Monitoring → anxiety (when excessive)
      {:anxiety, 0.3, delay: 60},
      # Monitoring → learning (2 min)
      {:learning_efficiency, 0.5, delay: 120},
      # Monitoring → performance (1 min)
      {:task_performance, 0.4, delay: 60}
    ]
  )

  defmodality(:error_awareness,
    layer: :l5_metacognitive,
    name: "Error Awareness",
    description: """
    Conscious recognition and acknowledgment of mistakes and errors.
    Range: 0.0 (error blindness/anosognosia) to 1.0 (hypersensitive to errors).

    **Neural Dissociation** (Nieuwenhuis et al., 2001; Overbeek et al., 2005):
    - **ERN (Error-Related Negativity)**: Unconscious error detection (dACC, 50-100ms)
    - **Pe (Error Positivity)**: Conscious error awareness (PPC, 200-500ms)
    - **Dissociation**: ERN without Pe = unconscious error (no awareness)
    - **Awareness required**: Pe amplitude correlates with subjective reports

    **Brain Regions**:
    - **Dorsal ACC (dACC)**: Automatic error detection (ERN generator)
    - **Rostral ACC (rACC)**: Affective response to errors
    - **Posterior Parietal Cortex (PPC)**: BA 7/40 - Conscious access (Pe generator)
    - **Anterior Insula**: Error salience, autonomic response
    - **Dorsolateral PFC**: Error utilization for behavioral adjustment

    **Error Types** (Reason, 1990):
    - **Slips**: Correct plan, faulty execution (attention lapse)
    - **Lapses**: Memory failures (forgetting)
    - **Mistakes**: Flawed plan (rule misapplication)
    - **Violations**: Intentional rule-breaking

    **EEG Time Course**:
    1. **ERN (50-100ms)**: Fast, automatic, ACC source, dopamine-modulated
    2. **Pe (200-500ms)**: Slow, conscious, PPC source, attention-dependent
    3. **Post-Error Slowing**: Behavioral adjustment (100-500ms later)

    **Individual Differences**:
    - **Enhanced ERN**: Anxiety (GAD, social anxiety), OCD, perfectionism
      - Hypervigilant error monitoring → performance anxiety
    - **Reduced ERN**: ADHD (inattention), psychopathy (lack of concern), schizophrenia
      - Impaired error detection → poor self-correction
    - **Reduced Pe**: Schizophrenia, anosognosia (damage to right hemisphere)
      - Error blindness despite ERN (know but don't know)

    **Neurotransmitter Effects**:
    - **Dopamine**: Modulates ERN amplitude (prediction error signaling)
      - High DA: Enhanced ERN (amphetamine, L-DOPA)
      - Low DA: Reduced ERN (Parkinson's disease)
    - **Serotonin**: Modulates Pe and error-related anxiety
      - SSRIs: Reduce error-related distress
    - **Norepinephrine**: Enhances Pe (arousal, conscious access)

    **Genetic Factors**:
    - **DRD2/DRD4** (dopamine receptors): Predict ERN amplitude
    - **5-HTTLPR** (serotonin transporter): S allele → larger ERN (anxiety link)
    - **COMT** (Val158Met): Val → larger ERN (lower PFC dopamine)

    **Growth Mindset** (Dweck, 2006; Moser et al., 2011):
    - **Fixed mindset**: Errors = failure → larger Pe, more negative affect
    - **Growth mindset**: Errors = learning → smaller Pe, better adjustment
    - **Neural**: Growth mindset → larger Pe (more attention to error information)

    **Post-Error Adjustments**:
    - **Post-Error Slowing (PES)**: Slower RT after error (strategic adaptation)
    - **Post-Error Accuracy**: Often increased (compensatory control)
    - **Locus of Control**: Internal LOC → better error utilization

    **Measurement**:
    - **EEG**: ERN amplitude, Pe amplitude, ERN-Pe dissociation
    - **Behavioral**: Error detection rate, post-error slowing, error correction
    - **Self-report**: Subjective error awareness ratings
    - **fMRI**: dACC, insula, PPC activation on error trials

    **Training**:
    - **Error-based learning**: Feedback timing, error salience
    - **Mindfulness**: Non-judgmental error awareness (reduces Pe affect)
    - **Neurofeedback**: ERN/Pe modulation training

    **Decay** (10 min): Error awareness fades quickly unless reinforced by feedback
    or rehearsal. Immediate feedback critical for error-based learning.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 10 minutes (fast decay)
    decay_params: %{half_life: 600},
    unit: "normalized",
    tags: ["error_awareness", "ERN", "Pe", "dACC"],
    metadata: %{
      category: "monitoring",
      brain_regions: ["dACC_BA24_32", "rACC", "PPC_BA7_40", "anterior_insula", "dlPFC"],
      eeg_signatures: ["ERN_50_100ms_dACC", "Pe_200_500ms_PPC"],
      dissociation: "ERN_without_Pe_unconscious_error",
      error_types: ["slips", "lapses", "mistakes", "violations"],
      neurotransmitters: ["dopamine_ERN", "serotonin_Pe_anxiety", "norepinephrine_Pe_arousal"],
      genetic: ["DRD2_DRD4", "5_HTTLPR_S_allele", "COMT_Val158Met"],
      clinical_enhanced_ERN: ["anxiety_GAD", "ocd", "perfectionism"],
      clinical_reduced_ERN: ["adhd", "psychopathy", "schizophrenia"],
      clinical_reduced_Pe: ["schizophrenia", "anosognosia"],
      growth_mindset: "dweck_2006_moser_2011",
      post_error: ["post_error_slowing", "post_error_accuracy", "behavioral_adjustment"],
      measurement: ["ERN_amplitude", "Pe_amplitude", "error_detection_rate", "post_error_slowing"],
      training: ["error_based_learning", "mindfulness", "ern_pe_neurofeedback"],
      theory: ["nieuwenhuis_2001_dissociation"]
    }
  )

  defresonance(:error_awareness,
    influences: [
      # Error awareness ← monitoring
      {:performance_monitoring, 0.7, delay: 0},
      # Error awareness → control (30s)
      {:cognitive_control, 0.6, delay: 30},
      # Error awareness → learning (1 min)
      {:learning_from_mistakes, 0.7, delay: 60},
      # Error awareness → shame (30s, depends on mindset)
      {:shame, 0.4, delay: 30},
      # Error awareness → correction (10s)
      {:behavioral_adjustment, 0.8, delay: 10}
    ]
  )

  defmodality(:progress_tracking,
    layer: :l5_metacognitive,
    name: "Progress Tracking",
    description: """
    Monitoring advancement toward goals and awareness of trajectory.
    Range: 0.0 (no tracking/lost) to 1.0 (precise progress awareness).

    **Computational Model** (Carver & Scheier, 1982, 1998):
    - **TOTE Loop** (Test-Operate-Test-Exit):
      1. **Test**: Compare current state to reference (goal)
      2. **Operate**: Act to reduce discrepancy
      3. **Test**: Re-evaluate progress
      4. **Exit**: When goal reached
    - **Negative Feedback**: Discrepancy reduction (approach goal)
    - **Positive Feedback**: Discrepancy amplification (avoid anti-goal)

    **Neural Architecture** (Kool & Botvinick, 2018; Holroyd & Yeung, 2012):
    - **Anterior Cingulate Cortex (ACC)**: Goal-state monitoring, discrepancy detection
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Goal maintenance, hierarchical planning
    - **Ventromedial PFC (vmPFC)**: BA 10 - Value computation, goal desirability
    - **Basal Ganglia**: Action selection, habit formation
      - **Striatum (dorsal)**: Goal-directed action selection
      - **Ventral striatum**: Reward prediction, motivation
    - **Hippocampus**: Episodic memory, temporal context

    **Progress Representations**:
    - **To-date progress**: How much accomplished (0.0 → current)
    - **To-go progress**: How much remains (current → 1.0)
    - **Velocity**: Rate of progress (derivative of position)
    - **Acceleration**: Change in velocity (learning curve)

    **Motivational Effects** (Bonezzi et al., 2011; Koo & Fishbach, 2012):
    - **Committed to goal**:
      - Focus on **to-go** (what remains) → enhanced motivation
      - "Still 40% to go!" → effort intensification
    - **Uncommitted to goal**:
      - Focus on **to-date** (what's done) → justifies disengagement
      - "Already 60% done!" → premature satisfaction

    **Implementation Intentions** (Gollwitzer, 1999; Gollwitzer & Sheeran, 2006):
    - **Format**: "If [situation X occurs], then [I will do behavior Y]"
    - **Neural**: Automatic cue-response binding (habit-like)
    - **Effect size**: Medium to large (d = 0.65) across domains
    - **Mechanism**: Offloads monitoring from working memory to environmental cues

    **Neurotransmitter Systems**:
    - **Dopamine**: Reward prediction, motivation for goal pursuit
      - Phasic DA: Signals progress toward goal (positive prediction error)
      - Tonic DA: Maintains goal pursuit motivation
    - **Norepinephrine**: Arousal, urgency, deadline pressure
    - **Serotonin**: Patience, willingness to wait for delayed rewards

    **Measurement**:
    - **Behavioral**: Milestone completion rates, velocity, accuracy
    - **Self-report**: Progress ratings (0-100%), satisfaction with progress
    - **Objective**: Percent complete, time to completion estimate
    - **fMRI**: ACC activation to progress feedback, striatal response to milestones

    **Progress Visualization**:
    - **Linear progress bar**: Simple, intuitive (most common)
    - **Goal gradient**: Acceleration near end (Heath et al., 2008)
    - **Milestone chunking**: Subgoals enhance persistence
    - **Gamification**: Points, badges, leaderboards

    **Individual Differences**:
    - **High monitoring**: Conscientious, goal-oriented, organized (Big Five)
    - **Low monitoring**: Spontaneous, present-focused, disorganized
    - **ADHD**: Impaired progress tracking (time blindness, poor planning)

    **Training**:
    - **Implementation intentions**: If-then planning
    - **Progress charts**: Visual feedback, milestone tracking
    - **Accountability**: Public commitment, social monitoring
    - **SMART goals**: Specific, Measurable, Achievable, Relevant, Time-bound

    **Decay** (2 hours): Progress awareness maintained across work sessions.
    Requires periodic check-ins to maintain accuracy. Long intervals → inaccurate estimates.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 2 hours (slow decay - stable across sessions)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["progress_tracking", "goal_monitoring", "self_regulation", "ACC"],
    metadata: %{
      category: "monitoring",
      brain_regions: [
        "ACC_BA24_32",
        "dlPFC_BA9_46",
        "vmPFC_BA10",
        "dorsal_striatum",
        "ventral_striatum",
        "hippocampus"
      ],
      neurotransmitters: [
        "dopamine_reward_prediction",
        "norepinephrine_urgency",
        "serotonin_patience"
      ],
      computational_model: [
        "carver_scheier_1982_TOTE",
        "negative_feedback_loop",
        "positive_feedback_loop"
      ],
      progress_types: ["to_date", "to_go", "velocity", "acceleration"],
      motivational_effects: ["committed_focus_to_go", "uncommitted_focus_to_date"],
      implementation_intentions: "gollwitzer_1999_d_0_65",
      visualization: [
        "linear_progress_bar",
        "goal_gradient",
        "milestone_chunking",
        "gamification"
      ],
      measurement: [
        "milestone_completion_rate",
        "progress_rating_0_100",
        "fmri_ACC_progress_feedback"
      ],
      training: ["implementation_intentions", "progress_charts", "accountability", "smart_goals"],
      theory: ["control_theory", "goal_systems_theory"]
    }
  )

  defresonance(:progress_tracking,
    influences: [
      # Progress tracking ← goal clarity (L6)
      {:goal_clarity, 0.6, delay: 0},
      # Progress → motivation (1 min)
      {:motivation, 0.5, delay: 60},
      # Progress → frustration down (2 min)
      {:frustration, -0.4, delay: 120},
      # Progress → persistence (1 min)
      {:persistence, 0.6, delay: 60},
      # Progress → efficacy (2 min, L6)
      {:self_efficacy, 0.5, delay: 120}
    ]
  )

  # ==========================================================================
  # REGULATION MODALITIES
  # ==========================================================================

  defmodality(:self_regulation_capacity,
    layer: :l5_metacognitive,
    name: "Self-Regulation Capacity",
    description: """
    Ability to exert self-control and regulate impulses, emotions, and behaviors.
    Range: 0.0 (complete dysregulation/impulsivity) to 1.0 (perfect self-control).

    **Neural Architecture** (Muraven & Baumeister, 2000; Heatherton & Wagner, 2011):
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Executive control, inhibition
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Value computation, decision-making
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Conflict monitoring, effort evaluation
    - **Inferior Frontal Gyrus (IFG)**: BA 44/45 - Response inhibition (right IFG)
    - **Ventral Striatum**: Reward processing, delay of gratification
    - **Amygdala**: Emotional reactivity (downregulated by PFC)

    **Ego Depletion Theory** (Baumeister et al., 1998; Hagger et al., 2010):
    - **Central Thesis**: Self-control is a limited resource that depletes with use
    - **Meta-analysis**: Medium effect size (d = 0.62) across 198 studies
    - **Controversial**: Replication debates (Vohs et al., 2021 vs Friese et al., 2019)
    - **Glucose Hypothesis**: Self-control requires glucose (Carter et al., 2015)
    - **Process Model**: Self-control as motivation-driven (Inzlicht & Schmeichel, 2012)

    **Executive Function Components** (Miyake et al., 2000; Diamond, 2013):
    - **Inhibition**: Suppress prepotent responses (Stroop, Go/No-Go)
    - **Shifting**: Switch between task sets (WCST, task-switching)
    - **Updating**: Working memory manipulation (n-back, keep-track)
    - **Unity/Diversity**: Common EF factor + specific components

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Reward sensitivity, delay discounting
      - High tonic DA: Better self-control (D2/D3 receptor density)
      - Low DA: Impulsivity (ADHD, addiction)
    - **Serotonin (5-HT)**: Behavioral inhibition, patience
      - SSRIs: Enhance impulse control
      - 5-HT depletion: Increased impulsivity, aggression
    - **Norepinephrine (NE)**: Arousal, alertness (optimal inverted-U)

    **Genetic Factors**:
    - **DRD4** (dopamine D4 receptor): 7R allele → reduced self-control (ADHD)
    - **5-HTTLPR** (serotonin transporter): S allele → impaired inhibition
    - **COMT** (catechol-O-methyltransferase): Val158Met → PFC dopamine (Val = lower)
    - **MAOA** (monoamine oxidase A): Low activity → aggression, poor impulse control

    **Marshmallow Test** (Mischel et al., 1989; Watts et al., 2018):
    - **Classic**: Delay of gratification predicts life outcomes (SAT, BMI)
    - **Replication**: Effect size smaller when controlling for SES (Watts et al., 2018)
    - **Neural**: vmPFC activation during delay predicts choice (McClure et al., 2004)
    - **Strategies**: Distraction, reappraisal, implementation intentions

    **Measurement**:
    - **Stroop Task**: Response inhibition, interference control
    - **Go/No-Go**: Motor inhibition (commission errors)
    - **Delay Discounting**: k parameter (steepness of temporal discounting)
    - **Self-Report**: Brief Self-Control Scale (Tangney et al., 2004)
    - **fMRI**: dlPFC activation during inhibition tasks

    **Individual Differences**:
    - **High**: Conscientiousness (Big Five), grit, mindfulness
    - **Low**: ADHD, addiction, borderline personality disorder, antisocial personality

    **Training Interventions**:
    - **Working Memory Training**: CogMed, dual n-back (transfer controversial)
    - **Mindfulness Meditation**: 8 weeks → ↑ dlPFC, ↑ inhibition (d = 0.37)
    - **Implementation Intentions**: "If X, then Y" → automated control (d = 0.65)
    - **Physical Exercise**: Aerobic exercise → ↑ executive function
    - **Glucose Replenishment**: Sugary drinks → temporary restoration (controversial)

    **Decay** (2 hours): Self-regulation capacity depletes with use (ego depletion).
    Restored by rest, sleep, glucose, positive mood, motivation, autonomous choice.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 2 hours (slow decay - resource model)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["self_regulation", "self_control", "inhibition", "dlPFC"],
    metadata: %{
      category: "regulation",
      brain_regions: [
        "dlPFC_BA9_46",
        "vmPFC_BA10_11",
        "ACC_BA24_32",
        "right_IFG_BA44_45",
        "ventral_striatum",
        "amygdala"
      ],
      neurotransmitters: [
        "dopamine_reward_delay",
        "serotonin_inhibition",
        "norepinephrine_arousal"
      ],
      theories: [
        "ego_depletion_baumeister_1998",
        "process_model_inzlicht_2012",
        "glucose_hypothesis_gailliot_2007"
      ],
      executive_functions: ["inhibition", "shifting", "updating"],
      genetic: ["DRD4_7R", "5_HTTLPR_S", "COMT_Val158Met", "MAOA_low_activity"],
      measurement: [
        "stroop_task",
        "go_no_go",
        "delay_discounting_k",
        "brief_self_control_scale"
      ],
      classic_studies: [
        "marshmallow_test_mischel_1989",
        "watts_replication_2018",
        "hagger_meta_analysis_2010"
      ],
      training: [
        "working_memory_training",
        "mindfulness_d_0_37",
        "implementation_intentions_d_0_65",
        "aerobic_exercise"
      ],
      clinical_low: ["adhd", "addiction", "borderline_pd", "antisocial_pd"]
    }
  )

  defresonance(:self_regulation_capacity,
    influences: [
      # Regulation ← awareness
      {:self_awareness_level, 0.6, delay: 0},
      # Regulation → control (30s)
      {:cognitive_control, 0.8, delay: 30},
      # Regulation → impulsivity down
      {:impulsivity, -0.7, delay: 0},
      # Regulation → stress resilience (2 min)
      {:stress_resilience, 0.5, delay: 120},
      # Regulation → emotion regulation (1 min)
      {:emotional_regulation, 0.7, delay: 60}
    ]
  )

  defmodality(:cognitive_control,
    layer: :l5_metacognitive,
    name: "Cognitive Control",
    description: """
    Executive control over cognitive processes: attention, working memory, task-switching.
    Range: 0.0 (cognitive chaos/distractibility) to 1.0 (perfect executive function).

    **Neural Architecture** (Miller & Cohen, 2001; Cole & Schneider, 2007):
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Top-down control, rule maintenance
    - **Ventrolateral PFC (vlPFC)**: BA 44/45/47 - Response selection, inhibition
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Conflict monitoring, control signals
    - **Parietal Cortex**: BA 7/40 - Attentional control, spatial working memory
    - **Basal Ganglia**: Action selection gating (cortico-striatal loops)
    - **Thalamus**: Relay station, gating of information flow

    **Miyake's Three-Factor Model** (Miyake et al., 2000; Friedman & Miyake, 2017):
    - **Inhibition**: Suppressing prepotent responses (Stroop, flanker, stop-signal)
      - Neural: Right IFG, pre-SMA, subthalamic nucleus
      - Measurement: Stop-signal reaction time (SSRT)
    - **Shifting**: Switching between task sets or mental sets (WCST, task-switching)
      - Neural: dlPFC, posterior parietal cortex, basal ganglia
      - Cost: Switch cost (RT difference between switch and repeat trials)
    - **Updating**: Working memory manipulation, monitoring (n-back, keep-track)
      - Neural: dlPFC, parietal cortex (dorsal attention network)
      - Capacity: ~7 items (Miller's magical number), ~4 chunks (Cowan, 2001)

    **Unity/Diversity Framework** (Miyake & Friedman, 2012):
    - **Common EF**: General executive control factor (unity)
    - **Specific Components**: Inhibition-specific, shifting-specific (diversity)
    - **Genetics**: Common EF highly heritable (h² = 0.99), specific less so

    **Dual Mechanisms** (Braver, 2012):
    - **Proactive Control**: Sustained goal maintenance (dlPFC sustained activity)
      - "Prepare in advance" - resource-intensive, strategic
      - Impaired in: Aging, ADHD, low working memory capacity
    - **Reactive Control**: Transient response to interference (just-in-time)
      - "React when needed" - less demanding, tactical
      - Compensatory strategy when proactive control fails

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Gating of working memory, cognitive flexibility
      - Optimal DA: Inverted-U (too little or too much impairs performance)
      - D1 receptors (PFC): Stability (maintain representations)
      - D2 receptors (striatum): Flexibility (update representations)
    - **Norepinephrine (NE)**: Arousal, alertness, gain modulation
      - Locus coeruleus → PFC: Inverted-U (Yerkes-Dodson law)
    - **Acetylcholine (ACh)**: Attention, learning signal
      - Basal forebrain → cortex: Enhances signal-to-noise ratio

    **Genetic Factors**:
    - **COMT** (Val158Met): PFC dopamine (Val = lower DA, better flexibility; Met = higher DA, better stability)
    - **DRD2** (dopamine D2 receptor): Striatal DA, cognitive flexibility
    - **DAT1** (dopamine transporter): DA reuptake, working memory
    - **CHRNA4** (nicotinic receptor): Attention, inhibition

    **Measurement Tasks**:
    - **Stroop Task**: Interference control, inhibition (color-word conflict)
    - **Flanker Task**: Response inhibition (congruent vs incongruent flankers)
    - **N-back Task**: Working memory updating (1-back, 2-back, 3-back)
    - **WCST** (Wisconsin Card Sorting Test): Set-shifting, perseveration
    - **Task-Switching**: Local switch cost, global switch cost, mixing cost

    **fMRI Patterns**:
    - **High control**: ↑ dlPFC, ↑ parietal, ↑ ACC, ↑ frontoparietal network
    - **Low control**: ↓ PFC, ↑ default mode network (interference)
    - **Network**: Frontoparietal control network (FPCN), dorsal attention network (DAN)

    **Individual Differences**:
    - **High control**: Fluid intelligence (g), academic achievement, career success
    - **Low control**: ADHD (inattention, impulsivity), schizophrenia (disorganization)
    - **Age effects**: Develops through childhood, peaks in 20s-30s, declines with aging

    **Training**:
    - **Working Memory Training**: CogMed, dual n-back (transfer controversial, d = 0.0-0.3)
    - **Video Games**: Action games → ↑ attention, ↑ switching (Green & Bavelier, 2012)
    - **Mindfulness Meditation**: 8 weeks → ↑ attention control (d = 0.31)
    - **Physical Exercise**: Aerobic → ↑ executive function (children, elderly)
    - **tDCS/TMS**: Prefrontal stimulation → temporary enhancement (effect size small)

    **Decay** (90 min): Cognitive control maintained during task engagement.
    Depletes with mental fatigue (vigilance decrement), restored by rest, breaks, task-switching.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 90 minutes (moderate decay - mental fatigue)
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["cognitive_control", "executive_function", "working_memory", "dlPFC"],
    metadata: %{
      category: "regulation",
      brain_regions: [
        "dlPFC_BA9_46",
        "vlPFC_BA44_45_47",
        "ACC_BA24_32",
        "parietal_BA7_40",
        "basal_ganglia",
        "thalamus"
      ],
      networks: ["frontoparietal_control_network", "dorsal_attention_network"],
      neurotransmitters: [
        "dopamine_inverted_U",
        "norepinephrine_arousal",
        "acetylcholine_attention"
      ],
      miyake_three_factors: ["inhibition", "shifting", "updating"],
      unity_diversity: ["common_EF_h2_0_99", "inhibition_specific", "shifting_specific"],
      dual_mechanisms: ["proactive_control_dlPFC", "reactive_control_transient"],
      genetic: ["COMT_Val158Met", "DRD2", "DAT1", "CHRNA4"],
      measurement_tasks: [
        "stroop_interference",
        "flanker_conflict",
        "n_back_working_memory",
        "wcst_set_shifting",
        "task_switching_cost"
      ],
      training: [
        "working_memory_cogmed_d_0_0_0_3",
        "video_games_attention",
        "mindfulness_d_0_31",
        "aerobic_exercise",
        "tdcs_tms_small_effect"
      ],
      clinical_low: ["adhd", "schizophrenia_disorganization"],
      theory: [
        "miyake_2000_three_factor",
        "braver_2012_dual_mechanisms",
        "miller_cohen_2001_pfc_control"
      ]
    }
  )

  defresonance(:cognitive_control,
    influences: [
      # Control ← regulation
      {:self_regulation_capacity, 0.7, delay: 0},
      # Control → attention (immediate)
      {:attention_control, 0.8, delay: 0},
      # Control → working memory (30s)
      {:working_memory_capacity, 0.6, delay: 30},
      # Control → cognitive load down (1 min)
      {:cognitive_load, -0.5, delay: 60},
      # Control → flexibility (2 min)
      {:cognitive_flexibility, 0.5, delay: 120}
    ]
  )

  defmodality(:emotional_regulation,
    layer: :l5_metacognitive,
    name: "Emotional Regulation",
    description: """
    Ability to modulate emotional experiences and expressions.
    Range: 0.0 (emotional dysregulation/reactivity) to 1.0 (perfect emotion modulation).

    **Neural Architecture** (Ochsner & Gross, 2005; Buhle et al., 2014):
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Effortful regulation (reappraisal)
    - **Ventrolateral PFC (vlPFC)**: BA 44/45/47 - Response inhibition, selection
    - **Dorsomedial PFC (dmPFC)**: BA 8/9 - Emotion monitoring, appraisal
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Emotion valuation, extinction
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Conflict detection, regulation effort
    - **Amygdala**: Emotional reactivity (downregulated by PFC during reappraisal)
    - **Insula**: Interoception, emotional awareness

    **Gross's Process Model** (Gross, 1998; Gross & Thompson, 2007):
    - **Situation Selection**: Choose/avoid emotion-eliciting situations
    - **Situation Modification**: Alter external situation to change emotion
    - **Attentional Deployment**: Distraction, concentration
    - **Cognitive Change**: Reappraisal (most studied, most effective)
    - **Response Modulation**: Suppression (effortful, less effective)

    **Reappraisal vs Suppression** (Gross & John, 2003; Webb et al., 2012):
    - **Cognitive Reappraisal**:
      - **Definition**: Change interpretation to alter emotion ("not so bad")
      - **Timing**: Early (antecedent-focused)
      - **Neural**: ↑ dlPFC, ↓ amygdala (successful downregulation)
      - **Effects**: ↓ negative emotion, ↓ physiological arousal, no social cost
      - **Meta-analysis**: d = 0.45 for negative emotion reduction
    - **Expressive Suppression**:
      - **Definition**: Inhibit emotion expression (hide feelings)
      - **Timing**: Late (response-focused)
      - **Neural**: ↑ vlPFC, persistent amygdala (emotion not reduced)
      - **Effects**: ↓ positive emotion, ↑ physiological arousal, social cost
      - **Meta-analysis**: d = 0.09 (minimal effectiveness)

    **Neurotransmitter Systems**:
    - **Serotonin (5-HT)**: Emotion modulation, negative affect
      - SSRIs: Enhance PFC-amygdala connectivity, ↓ amygdala reactivity
      - 5-HT depletion: Impaired emotion regulation, ↑ negative bias
    - **GABA**: Inhibitory neurotransmitter, anxiety reduction
      - Benzodiazepines: Enhance GABA → rapid anxiolysis
      - Low GABA: Anxiety disorders (panic, GAD)
    - **Oxytocin**: Social buffering, stress reduction
      - Intranasal oxytocin: ↓ amygdala reactivity to social threat

    **Genetic Factors**:
    - **5-HTTLPR** (serotonin transporter): S allele → ↑ amygdala reactivity, ↓ regulation
    - **COMT** (Val158Met): Met allele → better PFC function, better regulation
    - **MAOA** (monoamine oxidase A): Low activity → aggression, poor regulation
    - **OXTR** (oxytocin receptor): rs53576 GG → better social emotion regulation

    **Measurement**:
    - **Emotion Regulation Questionnaire (ERQ)**: Reappraisal and suppression subscales
    - **Difficulties in Emotion Regulation Scale (DERS)**: 36-item comprehensive assessment
    - **fMRI reappraisal task**: View negative images with "attend" vs "reappraise" instructions
      - Success: ↑ dlPFC, ↓ amygdala, ↓ self-reported negative emotion
    - **Heart rate variability (HRV)**: Resting HRV predicts emotion regulation ability

    **fMRI Meta-analysis** (Buhle et al., 2014; Kohn et al., 2014):
    - **Reappraisal**: ↑ dlPFC, ↑ vlPFC, ↓ amygdala (119 studies)
    - **Effect size**: Cohen's d = 0.91 for amygdala downregulation
    - **Network**: PFC → amygdala (top-down control)

    **Individual Differences**:
    - **High regulation**: Resilience, well-being, social functioning
    - **Low regulation**: Depression, anxiety, borderline personality disorder, PTSD
    - **Development**: Emerges in childhood, continues developing through adolescence

    **Clinical Applications**:
    - **Depression**: Rumination (maladaptive repetitive thought), ↓ reappraisal
    - **Anxiety Disorders**: Catastrophizing, hypervigilance, avoidance
    - **Borderline PD**: Extreme emotional dysregulation, impulsivity
    - **PTSD**: Re-experiencing, hyperarousal, emotion avoidance

    **Training Interventions**:
    - **Cognitive-Behavioral Therapy (CBT)**: Cognitive restructuring (reappraisal training)
    - **Dialectical Behavior Therapy (DBT)**: Emotion regulation skills (mindfulness, distress tolerance)
    - **Mindfulness-Based Cognitive Therapy (MBCT)**: Non-judgmental emotion awareness
    - **Emotion Regulation Training**: Explicit reappraisal practice (d = 0.35)
    - **Meta-analysis**: Reappraisal training → ↑ well-being (d = 0.23), ↓ depression (d = 0.34)

    **Decay** (90 min): Emotional regulation capacity depletes with repeated emotion regulation.
    Restored by rest, positive mood, social support, autonomy restoration.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 90 minutes (moderate decay - effort-dependent)
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["emotional_regulation", "reappraisal", "amygdala", "dlPFC"],
    metadata: %{
      category: "regulation",
      brain_regions: [
        "dlPFC_BA9_46",
        "vlPFC_BA44_45_47",
        "dmPFC_BA8_9",
        "vmPFC_BA10_11",
        "ACC_BA24_32",
        "amygdala",
        "insula"
      ],
      neurotransmitters: ["serotonin_ssri", "gaba_anxiety", "oxytocin_social_buffering"],
      process_model_gross_1998: [
        "situation_selection",
        "situation_modification",
        "attentional_deployment",
        "cognitive_change_reappraisal",
        "response_modulation_suppression"
      ],
      reappraisal_vs_suppression: [
        "reappraisal_d_0_45_effective",
        "suppression_d_0_09_ineffective"
      ],
      genetic: ["5_HTTLPR_S_allele", "COMT_Met", "MAOA_low_activity", "OXTR_rs53576_GG"],
      measurement: [
        "ERQ_reappraisal_suppression",
        "DERS_36_item",
        "fmri_reappraisal_task",
        "HRV_resting"
      ],
      fmri_meta_analysis: [
        "buhle_2014_119_studies",
        "dlPFC_up_amygdala_down",
        "downregulation_d_0_91"
      ],
      clinical_low: ["depression_rumination", "anxiety_catastrophizing", "borderline_pd", "ptsd"],
      training: [
        "cbt_cognitive_restructuring",
        "dbt_emotion_regulation_skills",
        "mbct_non_judgmental_awareness",
        "reappraisal_training_d_0_35"
      ],
      meta_analysis_training: ["wellbeing_d_0_23", "depression_d_0_34"],
      theory: ["gross_1998_process_model", "ochsner_gross_2005_neural_bases"]
    }
  )

  defresonance(:emotional_regulation,
    influences: [
      # Emotional regulation ← self-regulation
      {:self_regulation_capacity, 0.7, delay: 0},
      # Emotional regulation → stress down (1 min)
      {:stress, -0.6, delay: 60},
      # Emotional regulation → anxiety down (2 min)
      {:anxiety, -0.5, delay: 120},
      # Emotional regulation → resilience (3 min)
      {:emotional_resilience, 0.7, delay: 180},
      # Emotional regulation → well-being (5 min)
      {:well_being, 0.5, delay: 300}
    ]
  )

  # ==========================================================================
  # PERSPECTIVE MODALITY
  # ==========================================================================

  defmodality(:perspective_taking_ability,
    layer: :l5_metacognitive,
    name: "Perspective-Taking Ability",
    description: """
    Capacity to understand and adopt another person's mental states (Theory of Mind).
    Range: 0.0 (egocentrism/mindblindness) to 1.0 (perfect mentalizing).

    **Neural Architecture** (Frith & Frith, 2003; Van Overwalle, 2009):
    - **Temporoparietal Junction (TPJ)**: BA 39/40 - Self-other distinction, belief attribution
      - Right TPJ: Spontaneous mentalizing, false belief reasoning
      - Left TPJ: Language-mediated perspective-taking
    - **Medial Prefrontal Cortex (mPFC)**: BA 9/10 - Mental state attribution, self-reflection
      - Ventral mPFC: Affective states, person perception
      - Dorsal mPFC: Cognitive states, belief reasoning
    - **Precuneus**: BA 7 - First-person perspective, mental imagery
    - **Superior Temporal Sulcus (STS)**: Biological motion, intentionality
    - **Temporal Poles**: BA 38 - Social semantic knowledge

    **Theory of Mind Components** (Premack & Woodruff, 1978; Baron-Cohen et al., 1985):
    - **Cognitive ToM**: Understanding beliefs, knowledge, intentions
      - **First-order**: "Sally thinks the marble is in the basket"
      - **Second-order**: "John thinks that Mary thinks..."
      - **Development**: Emerges ~4 years (false belief task)
    - **Affective ToM**: Understanding emotions, feelings
      - **Empathy**: Sharing another's emotional state (affective resonance)
      - **Sympathy**: Concern for another's welfare (cognitive + affective)

    **Perspective-Taking Dimensions** (Davis, 1983; Batson, 2009):
    - **Visual**: "What do they see?" (Level 1, Level 2 VPT)
    - **Cognitive**: "What do they know/believe?" (false belief, epistemic states)
    - **Affective**: "What do they feel?" (emotion recognition, empathy)
    - **Motivational**: "What do they want?" (goal/intention understanding)

    **IRI Subscales** (Davis, 1983; Interpersonal Reactivity Index):
    - **Perspective-Taking (PT)**: Cognitive empathy, adopting others' viewpoints
    - **Fantasy (FS)**: Imaginative identification with fictional characters
    - **Empathic Concern (EC)**: Affective empathy, compassion
    - **Personal Distress (PD)**: Self-focused anxiety in response to others' distress

    **Neurotransmitter Systems**:
    - **Oxytocin**: Social cognition, trust, empathy
      - Intranasal oxytocin: ↑ eye gaze, ↑ empathic accuracy, ↑ trust
      - OXTR polymorphisms: GG genotype → better empathy
    - **Dopamine**: Social reward, motivation for social interaction
      - Low DA: Reduced social motivation (autism, schizophrenia)
    - **Serotonin**: Social dominance, aggression modulation
      - 5-HT modulation: Affects prosocial behavior, fairness

    **Genetic Factors**:
    - **OXTR** (oxytocin receptor): rs53576 GG → better empathy, social cognition
    - **CD38**: Oxytocin secretion regulator (rs3796863 AA → higher oxytocin)
    - **AVPR1A** (vasopressin receptor): Social bonding, pair bonding
    - **SLC6A4** (5-HTTLPR): S allele → reduced empathy, ↑ personal distress

    **Measurement**:
    - **Reading the Mind in the Eyes Test (RMET)**: Baron-Cohen 2001, 36 items
      - Identify mental states from eye region photographs
      - Sensitive to autism spectrum, schizophrenia
    - **False Belief Tasks**: Sally-Anne task, Smarties task, unexpected contents
      - Pass: Understand that others can have false beliefs
      - Fail: Assume others know what you know (egocentric)
    - **Faux Pas Test**: Detect social blunders (requires ToM + inhibition)
    - **IRI Perspective-Taking subscale**: 7-item self-report
    - **fMRI mentalizing tasks**: TPJ, mPFC activation to social stories

    **fMRI Patterns**:
    - **High mentalizing**: ↑ TPJ, ↑ mPFC, ↑ precuneus, ↑ STS (ToM network)
    - **Low mentalizing**: ↓ TPJ, ↓ mPFC (autism, alexithymia)
    - **Network**: Default mode network (DMN) overlaps with ToM network

    **Individual Differences**:
    - **High**: Prosocial behavior, social competence, empathy, female (d = 0.4)
    - **Low**: Autism spectrum disorder (mindblindness hypothesis), narcissistic personality
    - **Development**: Emerges 4 years (first-order), 6-7 years (second-order)

    **Clinical Extremes**:
    - **Autism Spectrum Disorder (ASD)**: Impaired cognitive ToM, preserved affective (controversial)
      - RMET performance: ↓ (d = 0.68 meta-analysis)
      - False belief: Delayed development, difficulty with complex ToM
      - Neural: ↓ TPJ, ↓ mPFC activation, atypical connectivity
    - **Schizophrenia**: Impaired ToM, paranoia (hypermentalizing?)
      - Neural: ↓ mPFC, ↑ TPJ (overactive attribution?)
    - **Narcissistic PD**: Cognitive ToM intact, affective ToM impaired (lack of empathy)
    - **Psychopathy**: Cognitive ToM intact, affective ToM severely impaired

    **Training**:
    - **Perspective-Taking Exercises**: Role-playing, perspective-writing
    - **Reading Literary Fiction**: Enhances ToM (Kidd & Castano, 2013) - controversial
    - **Video Games**: Some evidence for social games enhancing empathy
    - **Meta-cognitive Training (MCT)**: For schizophrenia, addresses jumping to conclusions
    - **Social Skills Training**: For autism, explicit teaching of ToM concepts

    **Decay** (2 hours): Perspective-taking ability maintained across social interactions.
    Reduced by cognitive load, stress, time pressure, egocentrism, self-focus.
    Enhanced by social motivation, mindfulness, cognitive flexibility.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 2 hours (slow decay - stable trait-like)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["perspective_taking", "theory_of_mind", "mentalizing", "TPJ"],
    metadata: %{
      category: "perspective",
      brain_regions: [
        "right_TPJ_BA39_40",
        "left_TPJ_BA39_40",
        "mPFC_BA9_10",
        "precuneus_BA7",
        "STS",
        "temporal_poles_BA38"
      ],
      networks: ["default_mode_network", "theory_of_mind_network"],
      neurotransmitters: [
        "oxytocin_social_cognition",
        "dopamine_social_reward",
        "serotonin_prosocial"
      ],
      tom_components: ["cognitive_tom_beliefs", "affective_tom_emotions"],
      tom_orders: ["first_order_4_years", "second_order_6_7_years"],
      dimensions: ["visual_VPT", "cognitive_belief", "affective_emotion", "motivational_goal"],
      iri_subscales: [
        "perspective_taking_PT",
        "fantasy_FS",
        "empathic_concern_EC",
        "personal_distress_PD"
      ],
      genetic: ["OXTR_rs53576_GG", "CD38_rs3796863_AA", "AVPR1A", "5_HTTLPR_S"],
      measurement: [
        "rmet_baron_cohen_2001",
        "sally_anne_false_belief",
        "smarties_unexpected_contents",
        "faux_pas_test",
        "iri_pt_subscale"
      ],
      clinical_low: [
        "autism_mindblindness_d_0_68",
        "schizophrenia_hypermentalizing",
        "narcissistic_pd_affective_impaired",
        "psychopathy_affective_severely_impaired"
      ],
      training: [
        "perspective_taking_exercises",
        "literary_fiction_kidd_castano_2013",
        "social_games",
        "mct_schizophrenia",
        "social_skills_training_autism"
      ],
      theory: [
        "premack_woodruff_1978_chimpanzee_tom",
        "baron_cohen_1985_false_belief",
        "frith_frith_2003_neural_tom"
      ]
    }
  )

  defresonance(:perspective_taking_ability,
    influences: [
      # Perspective-taking ← self-awareness
      {:self_awareness_level, 0.5, delay: 0},
      # Perspective-taking → empathy (L4, 30s)
      {:empathy, 0.8, delay: 30},
      # Perspective-taking → compassion (L4, 1 min)
      {:compassion, 0.6, delay: 60},
      # Perspective-taking → social connection (L4, 2 min)
      {:social_connection, 0.5, delay: 120},
      # Perspective-taking → conflict resolution (3 min)
      {:conflict_resolution_ability, 0.7, delay: 180}
    ]
  )
end
