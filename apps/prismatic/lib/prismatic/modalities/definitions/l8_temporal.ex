defmodule Prismatic.Modalities.Definitions.L8Temporal do
  @moduledoc """
  Layer 8: Temporal Modalities (8 modalities)

  Time perception, temporal processing, and temporal orientation mechanisms.
  These modalities represent how the brain processes temporal information across
  multiple scales - from milliseconds to years.

  ## Theoretical Foundations

  - **Internal Clock Models** (Treisman, 1963; Gibbon et al., 1984)
    - Pacemaker-accumulator model
    - Scalar timing (Weber's law for time)
  - **Striatal Beat Frequency (SBF) Model** (Matell & Meck, 2004)
    - Oscillatory neural populations
    - Coincidence detection in striatum
  - **State-Dependent Network Model** (Karmarkar & Buonomano, 2007)
    - Time encoded in network dynamics
    - Short-interval timing (<1s)
  - **Episodic Future Thinking** (Atance & O'Neill, 2001)
    - Mental time travel
    - Prospection (future-oriented thought)

  ## Neural Architecture

  - **Basal Ganglia**: Interval timing (seconds-to-minutes)
    - Striatum: Coincidence detection, beat frequency
    - Substantia nigra pars compacta: Dopaminergic pacemaker
  - **Cerebellum**: Millisecond timing, motor timing
    - Purkinje cells: Temporal prediction, error correction
  - **Prefrontal Cortex**: Working memory for time, temporal planning
    - dlPFC: Temporal organization, prospection
  - **Hippocampus**: Episodic time, temporal context memory
    - Time cells: Fire at specific moments in time
  - **Suprachiasmatic Nucleus (SCN)**: Circadian timing (24-hour)
    - Master clock, photic entrainment

  ## Time Scales

  - **Milliseconds (1-100ms)**: Motor timing, speech, cerebellum
  - **Seconds (100ms-5s)**: Interval timing, striatum, attention
  - **Minutes-Hours**: Circadian accumulation, dopamine, striatum
  - **Days**: Circadian rhythm, SCN, melatonin
  - **Weeks-Years**: Episodic memory, hippocampus, autobiographical

  ## Categories

  - **Perception**: time_perception, temporal_order, duration_estimation
  - **Prediction**: temporal_prediction, temporal_binding
  - **Orientation**: past_orientation, present_orientation, future_orientation

  ## Typical Decay

  Temporal modalities use exponential decay with half-lives ranging from
  30 minutes (temporal_binding) to 2 hours (time_perception). Temporal
  processing is relatively stable but degrades with fatigue, aging, and
  dopamine depletion.

  ## Resonance Patterns

  Temporal modalities bidirectionally influence:
  - L3 Cognitive (working memory, processing speed, executive function)
  - L5 Meta-cognitive (planning, prospective memory)
  - L7 Attentional (sustained attention, vigilance)
  - L1 Biological (circadian rhythm, sleep-wake cycle, dopamine)

  ## Clinical & Research Relevance

  - **Parkinson's Disease** - Impaired interval timing (dopamine depletion)
  - **Schizophrenia** - Temporal binding deficits, time distortion
  - **ADHD** - Time perception deficits, poor temporal foresight
  - **Autism Spectrum** - Atypical temporal processing, difficulty with change
  - **Aging** - Accelerated subjective time, prospective memory decline
  - **Depression** - Rumination (past-oriented), reduced future thinking
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # PERCEPTION MODALITIES
  # ==========================================================================

  defmodality(:time_perception,
    layer: :l8_temporal,
    name: "Time Perception (Subjective Time)",
    description: """
    Subjective experience and estimation of time passage.
    Range: 0.0 (complete temporal disorientation) to 1.0 (perfect time awareness).

    **Internal Clock Models**:

    1. **Pacemaker-Accumulator Model** (Treisman, 1963; Gibbon et al., 1984):
       - **Pacemaker**: Generates regular pulses (neural oscillations)
       - **Switch**: Gates pulses to accumulator (attention opens switch)
       - **Accumulator**: Counts pulses during interval
       - **Memory**: Stores pulse counts for comparison
       - **Decision**: Compares current count to memory (is interval over?)

    2. **Striatal Beat Frequency (SBF) Model** (Matell & Meck, 2004):
       - Cortical oscillators with different frequencies
       - Striatal medium spiny neurons (MSNs): Coincidence detectors
       - At target duration, specific oscillatory pattern detected
       - Dopamine: Modulates oscillatory speed (clock speed)

    3. **Scalar Timing (Weber's Law for Time)**:
       - Temporal variability ∝ interval duration
       - CV (coefficient of variation) = SD / Mean ≈ constant (~0.1-0.2)
       - Longer intervals → greater absolute error, constant relative error

    **Neural Architecture** (Merchant et al., 2013; Meck et al., 2008):

    - **Striatum (Caudate, Putamen)**: Interval timing (0.5-60s)
      - Medium spiny neurons (MSNs): Coincidence detection
      - Striatal dopamine: Clock speed modulation
      - Lesions: Impaired duration discrimination

    - **Substantia Nigra pars Compacta (SNc)**: Dopaminergic pacemaker
      - Tonic dopamine: Baseline clock speed
      - Phasic dopamine: Clock reset, salience-driven acceleration

    - **Cerebellum**: Millisecond timing (10-500ms)
      - Purkinje cells: Temporal prediction, motor timing
      - Eyeblink conditioning: Classical temporal conditioning
      - Lesions: Impaired motor timing, preserved interval timing

    - **Prefrontal Cortex (dlPFC)**: Working memory for time
      - BA 9/46: Temporal context maintenance
      - Time-distance neurons: Encode elapsed time

    - **Hippocampus**: Episodic time, temporal context
      - Time cells: Fire at specific moments in sequence
      - Temporal order memory (when did X happen?)

    - **Suprachiasmatic Nucleus (SCN)**: Circadian timing (24-hour)
      - Master circadian clock
      - Photic entrainment (light → retina → SCN)

    **Neurotransmitter Systems**:

    - **Dopamine**: Clock speed modulator
      - **High dopamine** → faster clock (overestimation, time flies)
        - Cocaine, methamphetamine: Accelerated subjective time
      - **Low dopamine** → slower clock (underestimation, time drags)
        - Parkinson's disease: Underestimation of intervals
        - Haloperidol (D2 antagonist): Slowed clock
      - **DA agonists** (L-DOPA): Speed up clock
      - **DA antagonists** (antipsychotics): Slow down clock

    - **Acetylcholine**: Attentional modulation of timing
      - Opens "switch" in pacemaker-accumulator model
      - Cholinergic enhancement → improved temporal attention

    - **Norepinephrine**: Arousal-dependent timing
      - High arousal → faster subjective time
      - Low arousal → slower subjective time

    **Time Distortions**:

    1. **Oddball Effect** (Tse et al., 2004):
       - Novel/salient stimulus → subjective time expansion (~30% longer)
       - Mechanism: ↑ attention, ↑ encoding density
       - Example: Car accident feels slow-motion

    2. **Retrospective vs Prospective Timing**:
       - **Prospective**: Knowing you'll estimate duration (attention-based)
         - Attended intervals feel longer (more pulses accumulated)
       - **Retrospective**: Surprise duration question (memory-based)
         - Eventful intervals feel longer (more memories encoded)

    3. **Filled vs Empty Intervals**:
       - Filled (stimuli present): Feel longer prospectively
       - Empty (nothing happening): Feel longer retrospectively

    4. **Age-Related Acceleration**:
       - Subjective time speeds up with age (~10% per decade)
       - Mechanisms: ↓ dopamine, ↓ novelty, ↓ encoding density
       - Proportional theory: Year is smaller fraction of life

    **Measurement**:

    1. **Verbal Estimation**: "How long was that interval?" (seconds)
       - Simple, but language-dependent

    2. **Production**: "Press button when 5 seconds elapsed"
       - Motor confound (response time)

    3. **Reproduction**: Experience interval, then reproduce it
       - Combined perception + production

    4. **Temporal Bisection**:
       - Learn short (2s) and long (8s) anchors
       - Classify intermediate durations (3s, 4s, 5s...)
       - Bisection point: PSE (point of subjective equality)

    5. **Temporal Generalization**:
       - Learn standard duration (5s)
       - Judge if test durations match standard
       - Generalization gradient (bell curve around standard)

    **Genetic Factors**:

    - **DRD2** (dopamine D2 receptor): Taq1A polymorphism
      - A1 allele: ↓ striatal D2 receptors
      - Altered time perception (inconsistent findings)

    - **COMT** (Val158Met): Dopamine degradation
      - Val: Lower dopamine, slower clock (underestimation)
      - Met: Higher dopamine, faster clock (overestimation)

    - **CLOCK gene**: Circadian rhythm regulation
      - Polymorphisms: Altered circadian timing, sleep phase

    **Individual Differences**:

    - **High accuracy**: Musicians (temporal training), dancers, athletes
    - **Low accuracy**: Parkinson's disease, ADHD, schizophrenia, aging
    - **Impulsivity**: Steeper temporal discounting, present-bias

    **Clinical Relevance**:

    - **Parkinson's Disease**: Underestimation (dopamine depletion)
      - L-DOPA: Normalizes time perception

    - **Schizophrenia**: Time distortion, temporal disintegration
      - Dopamine dysregulation (↑ striatal, ↓ cortical)

    - **ADHD**: Time blindness, poor prospective timing
      - Methylphenidate: Improves time perception

    - **Depression**: Slowed subjective time (anhedonia)
      - Time drags, future feels distant

    - **Mania**: Accelerated subjective time
      - Racing thoughts, time flies

    **Interventions**:

    - **Temporal Training**: Repeated duration discrimination → ↑ accuracy (~20%)
    - **Meditation**: Mindfulness → ↑ present-moment awareness, ↑ temporal resolution
    - **Music Training**: Rhythm practice → ↑ temporal precision
    - **Pharmacological**: L-DOPA (Parkinson's), methylphenidate (ADHD)

    **Decay** (2 hours): Time perception accuracy degrades with fatigue, low dopamine.
    Restored by rest, arousal, dopamine, temporal recalibration.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 2 hours (slow decay - relatively stable)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["time_perception", "subjective_time", "interval_timing", "dopamine"],
    metadata: %{
      category: "perception",
      brain_regions: [
        "striatum_caudate_putamen_MSN_coincidence_detection",
        "SNc_substantia_nigra_dopaminergic_pacemaker",
        "cerebellum_purkinje_millisecond_timing",
        "dlPFC_BA9_46_working_memory_time",
        "hippocampus_time_cells_episodic_time",
        "SCN_suprachiasmatic_nucleus_circadian_24h"
      ],
      neurotransmitters: [
        "dopamine_SNc_clock_speed_modulator",
        "dopamine_high_faster_clock_overestimation",
        "dopamine_low_slower_clock_underestimation",
        "acetylcholine_switch_attentional_gating",
        "norepinephrine_arousal_dependent_timing"
      ],
      theories: [
        "pacemaker_accumulator_treisman_1963_gibbon_1984",
        "striatal_beat_frequency_SBF_matell_meck_2004",
        "scalar_timing_weber_law_CV_constant",
        "state_dependent_network_karmarkar_2007"
      ],
      time_scales: [
        "milliseconds_1_100ms_cerebellum_motor",
        "seconds_100ms_5s_striatum_interval",
        "minutes_hours_circadian_accumulation_dopamine",
        "days_circadian_rhythm_SCN_melatonin",
        "weeks_years_episodic_hippocampus_autobiographical"
      ],
      distortions: [
        "oddball_effect_tse_2004_novel_30_percent_longer",
        "prospective_attended_longer_attention_pulses",
        "retrospective_eventful_longer_memory_encoding",
        "filled_vs_empty_intervals",
        "age_acceleration_10_percent_per_decade_dopamine"
      ],
      genetic: [
        "DRD2_Taq1A_A1_altered_perception",
        "COMT_Val_slower_Met_faster_clock",
        "CLOCK_gene_circadian_polymorphisms"
      ],
      measurement: [
        "verbal_estimation_seconds",
        "production_press_when_elapsed",
        "reproduction_experience_reproduce",
        "temporal_bisection_PSE_point_subjective_equality",
        "temporal_generalization_bell_curve_standard"
      ],
      interventions: [
        "temporal_training_duration_discrimination_20_percent",
        "meditation_mindfulness_temporal_resolution",
        "music_training_rhythm_precision",
        "L_DOPA_parkinsons_methylphenidate_ADHD"
      ],
      clinical: [
        "parkinsons_underestimation_dopamine_depletion",
        "schizophrenia_distortion_dysregulation",
        "ADHD_time_blindness_prospective",
        "depression_slowed_subjective_time",
        "mania_accelerated_racing_thoughts"
      ]
    }
  )

  defresonance(:time_perception,
    influences: [
      # Time perception → temporal planning (immediate)
      {:temporal_planning, 0.7, delay: 0},
      # Time perception → working memory (time context)
      {:working_memory, 0.5, delay: 30},
      # Time perception → future orientation
      {:future_orientation, 0.6, delay: 60},
      # Time perception → dopamine (bidirectional)
      {:dopamine_level, 0.4, delay: 0},
      # Time perception → attention (prospective timing)
      {:sustained_attention, 0.5, delay: 30}
    ]
  )

  defmodality(:temporal_order,
    layer: :l8_temporal,
    name: "Temporal Order (Sequential Memory)",
    description: """
    Ability to correctly sequence events in time (what came first?).
    Range: 0.0 (complete order confusion) to 1.0 (perfect temporal sequencing).

    **Theoretical Foundations**:

    1. **Temporal Context Model (TCM)** (Howard & Kahana, 2002):
       - Events encoded with temporal context (slowly drifting state)
       - Context drift: Each event shifts context gradually
       - Retrieval: Context reinstated, activates temporally close items
       - Contiguity effect: Items studied together recalled together

    2. **Hippocampal Time Cells** (Eichenbaum, 2014; MacDonald et al., 2011):
       - Neurons fire at specific moments in temporal sequence
       - Sequential activation: Time cell A → B → C (temporal scaffold)
       - Temporal bridging: Spans delays, maintains sequence
       - Lesions: Impaired temporal order, preserved item recognition

    3. **Prefrontal Cortex Sequential Processing** (Fuster, 2001):
       - dlPFC: Active maintenance of temporal sequences
       - Neurons encode ordinal position (1st, 2nd, 3rd...)
       - Working memory buffer for recent temporal order

    **Neural Architecture** (Shimamura et al., 1990; Konishi et al., 2002):

    - **Hippocampus**: Temporal order memory (episodic sequencing)
      - CA1 time cells: Fire at specific moments in sequence
      - CA3 pattern separation: Distinguish similar temporal contexts
      - Dentate gyrus: Temporal pattern separation
      - Lesions: Severe temporal order deficits, intact item memory

    - **Prefrontal Cortex (PFC)**: Strategic temporal organization
      - **dlPFC** (BA 9/46): Sequential working memory, order maintenance
      - **Ventrolateral PFC (vlPFC)**: Temporal clustering, organization
      - **Medial PFC**: Temporal schema, event boundaries
      - Lesions: Temporal order errors, source confusion

    - **Parietal Cortex**: Temporal attention, order processing
      - Inferior parietal lobule (IPL): Temporal sequence encoding
      - Precuneus: Temporal imagery, mental time travel

    - **Basal Ganglia**: Sequential action learning
      - Striatum: Habitual sequences, procedural temporal order
      - Parkinson's disease: Impaired action sequences

    **Neurotransmitter Systems**:

    - **Dopamine**: Temporal credit assignment, sequence learning
      - Striatal dopamine: Reinforcement learning over time
      - Temporal difference (TD) errors: Prediction error propagation
      - Low dopamine (Parkinson's): Impaired sequence learning

    - **Acetylcholine**: Hippocampal temporal encoding
      - Cholinergic neurons (medial septum): Theta rhythm (4-8 Hz)
      - Theta phase precession: Temporal code in hippocampus
      - Cholinergic depletion (Alzheimer's): Temporal order deficits

    - **Glutamate**: Hippocampal-cortical temporal binding
      - NMDA receptors: Long-term potentiation (LTP), sequence formation
      - Memantine (NMDA antagonist): Impaired temporal learning

    **Temporal Order Tasks**:

    1. **Recency Discrimination**:
       - "Which word was presented more recently: A or B?"
       - Sensitive to hippocampal damage

    2. **Temporal Order Reconstruction**:
       - Presented: A-B-C-D-E
       - Recall: "What order were they in?"
       - Requires both item and order memory

    3. **Sequence Learning** (Serial Reaction Time, SRT):
       - Motor sequence: 1-2-4-3-2-1...
       - Implicit learning: RT decreases with repeated sequence
       - Explicit awareness: Can report sequence

    4. **Episodic Temporal Order**:
       - "Did breakfast or lunch come first?" (hours/days)
       - Autobiographical timeline

    **Contiguity Effects** (Kahana, 1996):

    - **Forward asymmetry**: Recall A → likely recall B (next item)
    - **Backward asymmetry**: Recall B → sometimes recall A (previous)
    - **Temporal clustering**: Items studied together recalled together
    - **Lag-CRP** (conditional response probability): Peaks at lag +1

    **Measurement**:

    1. **Temporal Order Judgment (TOJ)**:
       - Two stimuli (A, B) separated by 10-500ms
       - "Which came first?"
       - Threshold: ~20-50ms (70% accuracy)

    2. **Recency Judgment**:
       - Two items from study list
       - "Which was more recent?"
       - Accuracy decreases with temporal distance

    3. **Sequence Reproduction**:
       - Study: A-B-C-D-E
       - Test: Reproduce order
       - Measure: Kendall's Tau (rank correlation)

    **Genetic Factors**:

    - **APOE ε4**: Alzheimer's risk allele
      - Impaired temporal order memory (hippocampal vulnerability)

    - **COMT** (Val158Met): Dopamine degradation
      - Met: Better hippocampal function, better temporal order

    - **BDNF** (Val66Met): Brain-derived neurotrophic factor
      - Met: Reduced hippocampal BDNF, impaired episodic memory

    **Individual Differences**:

    - **High accuracy**: Young adults, musicians (temporal training), episodic memory experts
    - **Low accuracy**: Aging (hippocampal atrophy), Alzheimer's disease, amnesia
    - **Developmental**: Children improve until adolescence (hippocampal maturation)

    **Clinical Relevance**:

    - **Alzheimer's Disease**: Severe temporal order deficits
      - Hippocampal degeneration, cholinergic loss
      - Donepezil (cholinesterase inhibitor): Modest benefit

    - **Schizophrenia**: Temporal order confusion, source monitoring deficits
      - Hippocampal dysfunction, dopamine dysregulation

    - **Parkinson's Disease**: Sequential action deficits
      - Striatal dopamine depletion
      - L-DOPA: Improves sequence learning

    - **Frontal Lobe Lesions**: Strategic temporal organization deficits
      - Confabulation (incorrect temporal sequencing)

    **Interventions**:

    - **Method of Loci** (Memory Palace): Spatial-temporal scaffolding
    - **Chunking**: Group items into temporal clusters (reduce load)
    - **Rehearsal**: Mental replay strengthens temporal associations
    - **Sleep**: Memory consolidation strengthens temporal order (hippocampal replay)

    **Decay** (90 min): Temporal order memory decays faster than item memory.
    Recent order better remembered than distant order. Restored by retrieval, sleep.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 90 minutes (moderate decay - faster than item memory)
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["temporal_order", "sequential_memory", "time_cells", "hippocampus"],
    metadata: %{
      category: "perception",
      brain_regions: [
        "hippocampus_CA1_time_cells_sequential_activation",
        "hippocampus_CA3_pattern_separation_temporal_context",
        "dentate_gyrus_temporal_pattern_separation",
        "dlPFC_BA9_46_sequential_working_memory",
        "vlPFC_temporal_clustering_organization",
        "medial_PFC_temporal_schema_boundaries",
        "IPL_inferior_parietal_temporal_sequence",
        "precuneus_temporal_imagery_mental_time_travel",
        "striatum_habitual_sequences_procedural"
      ],
      neurotransmitters: [
        "dopamine_striatal_temporal_credit_assignment_TD_error",
        "acetylcholine_medial_septum_theta_4_8Hz_phase_precession",
        "glutamate_NMDA_LTP_sequence_formation"
      ],
      theories: [
        "temporal_context_model_TCM_howard_kahana_2002",
        "hippocampal_time_cells_eichenbaum_2014",
        "prefrontal_sequential_processing_fuster_2001",
        "contiguity_effect_kahana_1996_forward_asymmetry"
      ],
      tasks: [
        "recency_discrimination_which_more_recent",
        "temporal_order_reconstruction_recall_sequence",
        "SRT_serial_reaction_time_implicit_learning",
        "episodic_temporal_order_autobiographical"
      ],
      contiguity: [
        "forward_asymmetry_recall_A_then_B",
        "backward_asymmetry_recall_B_sometimes_A",
        "temporal_clustering_studied_together_recalled_together",
        "lag_CRP_peaks_lag_plus_1"
      ],
      genetic: [
        "APOE_e4_alzheimers_risk_impaired_order",
        "COMT_Met_better_hippocampal_temporal",
        "BDNF_Val66Met_reduced_hippocampal"
      ],
      measurement: [
        "TOJ_temporal_order_judgment_20_50ms_threshold",
        "recency_judgment_temporal_distance",
        "sequence_reproduction_kendall_tau_rank"
      ],
      interventions: [
        "method_of_loci_memory_palace_spatial_temporal",
        "chunking_temporal_clusters_reduce_load",
        "rehearsal_mental_replay_strengthen",
        "sleep_consolidation_hippocampal_replay"
      ],
      clinical: [
        "alzheimers_severe_deficits_hippocampal_cholinergic",
        "schizophrenia_confusion_source_monitoring",
        "parkinsons_sequential_action_striatal_dopamine",
        "frontal_lesions_confabulation_incorrect_sequence"
      ]
    }
  )

  defresonance(:temporal_order,
    influences: [
      # Temporal order → episodic memory (immediate)
      {:episodic_memory, 0.8, delay: 0},
      # Temporal order → working memory (sequence maintenance)
      {:working_memory, 0.6, delay: 30},
      # Temporal order → source memory (when/where)
      {:source_memory, 0.7, delay: 0},
      # Temporal order → hippocampal function (bidirectional)
      {:hippocampal_integrity, 0.5, delay: 60},
      # Temporal order → planning (sequential organization)
      {:planning, 0.5, delay: 60}
    ]
  )

  defmodality(:duration_estimation,
    layer: :l8_temporal,
    name: "Duration Estimation (Interval Judgment)",
    description: """
    Ability to accurately estimate elapsed time intervals.
    Range: 0.0 (completely inaccurate) to 1.0 (perfect duration estimation).

    **Pacemaker-Accumulator Mechanisms** (Gibbon et al., 1984):

    - **Pacemaker rate**: Dopamine modulates pulse frequency
    - **Attention**: Opens/closes switch (gates pulses to accumulator)
    - **Arousal**: ↑ arousal → ↑ pacemaker rate → overestimation
    - **Memory storage**: Reference memory for trained durations
    - **Comparison**: Current accumulator count vs memory

    **Neural Substrates** (Coull et al., 2011; Merchant et al., 2013):

    - **Striatum**: Duration-selective neurons (fire for specific intervals)
      - Ramping activity: Linear increase during interval
      - Peak activity at target duration
      - Dopamine D2 receptor density correlates with timing accuracy

    - **Supplementary Motor Area (SMA)**: Motor timing preparation
      - Pre-SMA: Temporal preparation, duration encoding
      - SMA-proper: Motor execution timing

    - **Inferior Parietal Cortex**: Temporal accumulation
      - Magnitude system (ATOM theory): Time, space, number
      - Parietal accumulator: Pulse integration

    - **Insula**: Subjective duration, interoceptive timing
      - Awareness of time passage (metacognitive)
      - Anterior insula: Salience of temporal information

    **Duration Estimation Biases**:

    1. **Vierordt's Law** (1868): Regression to mean
       - Short durations overestimated
       - Long durations underestimated
       - Crossover point: ~700-900ms (neither over nor under)

    2. **Temporal Reproduction Ratio**:
       - Ratio = Reproduced / Actual
       - Ratio > 1: Overestimation
       - Ratio < 1: Underestimation
       - Healthy adults: Ratio ≈ 0.9-1.1 (within 10%)

    3. **Modality Effects**:
       - Auditory intervals perceived longer than visual (10-20%)
       - Tactile similar to auditory
       - Mechanism: Auditory system optimized for temporal processing

    4. **Stimulus Complexity**:
       - Complex stimuli → longer perceived duration
       - Mechanism: ↑ processing, ↑ attention, ↑ accumulated pulses

    **Factors Affecting Duration Estimation**:

    - **Dopamine**: Primary modulator
      - Amphetamine, cocaine → overestimation (faster clock)
      - Haloperidol, antipsychotics → underestimation (slower clock)
      - Parkinson's disease → underestimation (↓ dopamine)

    - **Attention**: Divided attention → underestimation
      - Dual-task: Attention to time vs attention to other task
      - Switch not fully open → fewer pulses accumulated

    - **Arousal**: High arousal → overestimation
      - Anxiety, fear, threat → time expands
      - Boredom → time drags (retrospectively feels long)

    - **Age**: Older adults → underestimation
      - ↓ dopamine, ↓ clock speed
      - Subjective time accelerates with age

    **Measurement Tasks**:

    1. **Verbal Estimation**: "How many seconds was that?"
       - Range: 1-60 seconds typically
       - Accuracy: ±10-20% healthy adults

    2. **Temporal Production**: "Press when 5 seconds elapsed"
       - Tests internal clock accuracy
       - Variability (CV): ~10-20%

    3. **Temporal Reproduction**:
       - Encode: Watch 7-second interval
       - Reproduce: Hold button for same duration
       - Most direct measure of interval timing

    4. **Temporal Discrimination**:
       - Standard: 1000ms
       - Comparison: 900ms or 1100ms
       - "Was comparison shorter or longer?"
       - Difference threshold: ~10-15% (Weber fraction)

    **Weber's Law for Time**:

    - ΔT / T = constant (Weber fraction ≈ 0.10-0.15)
    - Longer intervals → greater absolute error
    - Constant relative error (scalar property)
    - Example: Distinguish 1.0s vs 1.1s (10%), also 10.0s vs 11.0s (10%)

    **Genetic Factors**:

    - **DRD2** (dopamine D2 receptor): Striatal receptor density
      - A1 allele: ↓ D2 receptors, altered duration estimation

    - **DAT1** (dopamine transporter): 10R allele
      - ADHD association, impaired duration discrimination

    **Interventions**:

    - **Temporal Training**: Repeated duration practice → ↑ accuracy (~20-30%)
    - **Feedback**: Immediate feedback on errors → rapid learning
    - **Music Training**: Rhythm practice → ↑ millisecond timing
    - **Meditation**: Present-moment focus → ↑ temporal awareness

    **Decay** (90 min): Duration estimation accuracy degrades with time-on-task.
    Restored by breaks, temporal recalibration (feedback).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 90 minutes
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["duration_estimation", "interval_timing", "weber_law", "striatum"],
    metadata: %{
      category: "perception",
      brain_regions: [
        "striatum_duration_selective_neurons_ramping",
        "SMA_pre_SMA_temporal_preparation_duration_encoding",
        "inferior_parietal_cortex_accumulation_ATOM",
        "insula_subjective_duration_interoceptive"
      ],
      neurotransmitters: [
        "dopamine_clock_speed_modulator_primary",
        "amphetamine_overestimation_faster_clock",
        "haloperidol_underestimation_slower_clock"
      ],
      biases: [
        "vierordt_law_1868_regression_mean_short_over_long_under",
        "temporal_reproduction_ratio_0_9_1_1_within_10_percent",
        "auditory_longer_than_visual_10_20_percent",
        "complex_stimuli_longer_perceived_duration"
      ],
      factors: [
        "dopamine_primary_modulator_parkinsons_underestimation",
        "attention_divided_underestimation_switch_not_open",
        "arousal_high_overestimation_anxiety_fear",
        "age_older_underestimation_dopamine_decline"
      ],
      weber_law: "delta_T_over_T_constant_0_10_0_15_scalar_property",
      genetic: ["DRD2_A1_altered_estimation", "DAT1_10R_ADHD_impaired_discrimination"],
      measurement: [
        "verbal_estimation_1_60s_plus_minus_10_20_percent",
        "temporal_production_press_when_elapsed",
        "temporal_reproduction_encode_reproduce_direct",
        "temporal_discrimination_difference_threshold_10_15_percent"
      ],
      interventions: [
        "temporal_training_20_30_percent_improvement",
        "feedback_immediate_rapid_learning",
        "music_training_rhythm_millisecond",
        "meditation_present_moment_temporal_awareness"
      ]
    }
  )

  defresonance(:duration_estimation,
    influences: [
      # Duration → time perception (immediate)
      {:time_perception, 0.8, delay: 0},
      # Duration → temporal planning (knowing how long)
      {:temporal_planning, 0.6, delay: 30},
      # Duration → working memory (interval maintenance)
      {:working_memory, 0.5, delay: 30},
      # Duration → dopamine (bidirectional - clock speed)
      {:dopamine_level, 0.4, delay: 0}
    ]
  )

  defmodality(:temporal_prediction,
    layer: :l8_temporal,
    name: "Temporal Prediction (Anticipatory Timing)",
    description: """
    Ability to predict when events will occur and prepare motor/cognitive responses.
    Range: 0.0 (no prediction, reactive only) to 1.0 (perfect temporal anticipation).

    **Predictive Coding Framework** (Friston, 2005; Rao & Ballard, 1999):

    - **Prediction**: Internal model generates expected sensory input
    - **Prediction error**: Actual - Predicted (mismatch signal)
    - **Model update**: Minimize prediction error (learning)
    - **Temporal prediction**: When will stimulus occur?

    **Neural Mechanisms** (Nobre & van Ede, 2018; Schubotz, 2007):

    - **Cerebellum**: Forward model, temporal prediction error
      - **Purkinje cells**: Compare predicted vs actual timing
      - **Climbing fibers**: Signal timing errors (teaching signal)
      - **Eyeblink conditioning**: Classic temporal learning paradigm
        - Tone (CS) → Air puff (US) with 500ms delay
        - Learn to blink at ~450ms (anticipatory CR)
      - **Lesions**: Impaired anticipatory timing, preserved reactive

    - **Basal Ganglia**: Reward-based temporal prediction
      - **Striatal dopamine**: Temporal difference (TD) learning
      - **TD error**: δ(t) = r(t) + γV(t+1) - V(t)
      - **Phasic dopamine**: Signals timing prediction errors
        - Early reward → positive PE (dopamine burst)
        - Late reward → negative PE (dopamine dip)
        - Omitted reward → negative PE

    - **Supplementary Motor Area (SMA)**: Motor timing preparation
      - **Pre-SMA**: Temporal cueing, anticipatory set
      - **Contingent Negative Variation (CNV)**: ERP during temporal preparation
        - Slow negative wave 300-2000ms before expected stimulus
        - Amplitude correlates with temporal certainty

    - **Prefrontal Cortex**: Cognitive temporal prediction
      - **dlPFC**: Working memory for temporal rules
      - **Anterior Cingulate**: Monitoring temporal prediction errors

    **Temporal Cueing Effects** (Nobre & Coull, 2010):

    1. **Rhythmic Cueing**:
       - Regular rhythm (1 Hz) → entrainment
       - Attention peaks at expected moments
       - Facilitation: RT ↓ ~30-50ms for on-beat targets
       - Neural entrainment: Oscillatory phase alignment

    2. **Symbolic Cueing**:
       - Cue indicates when target appears (e.g., "500ms")
       - Valid cue → faster RT (~50-100ms benefit)
       - Invalid cue → slower RT (temporal orienting cost)

    3. **Hazard Function**:
       - Foreperiod: Time between warning and target
       - Conditional probability of target ↑ as time elapses
       - RT ↓ with longer foreperiod (temporal preparation)

    **Temporal Expectation Types**:

    1. **Explicit Temporal Expectation**:
       - Consciously aware of temporal structure
       - "Target appears 1 second after cue"
       - dlPFC-dependent (working memory)

    2. **Implicit Temporal Expectation**:
       - Learned temporal regularities (no awareness)
       - Statistical learning of intervals
       - Cerebellum, basal ganglia-dependent

    **Neurotransmitter Systems**:

    - **Dopamine**: Temporal prediction error signaling
      - **Phasic dopamine**: TD error signal
      - **Schultz paradigm** (1990s): Monkey reward timing
        - Unpredicted reward → dopamine burst
        - Predicted reward → dopamine to predictor (cue)
        - Omitted reward → dopamine dip

    - **Acetylcholine**: Temporal attention, uncertainty
      - Cholinergic enhancement → better temporal cueing
      - Nicotine: ↑ temporal attention

    **Measurement**:

    1. **Foreperiod Paradigm**:
       - Warning signal → variable foreperiod → target
       - RT as function of foreperiod
       - Shorter foreperiod → longer RT (less preparation)

    2. **Temporal Orienting** (Coull & Nobre, 1998):
       - Cue: "Target in 600ms" (valid 80%)
       - Measure RT for valid vs invalid cues
       - Temporal orienting effect: ~50-100ms

    3. **Synchronization-Continuation Task**:
       - **Synchronization**: Tap along with metronome
       - **Continuation**: Metronome stops, continue tapping
       - Measures internal clock stability

    4. **Eyeblink Conditioning**:
       - Tone (CS) → delay → air puff (US)
       - Measure % anticipatory blinks (before US)
       - Timing of blink peak (should be ~50ms before US)

    **Clinical Relevance**:

    - **Cerebellar Lesions**: Impaired motor timing
      - No anticipatory eyeblink conditioning
      - Ataxia: Poor temporal coordination

    - **Parkinson's Disease**: Impaired temporal prediction
      - Dopamine depletion → poor TD learning
      - Impaired anticipatory motor timing

    - **Schizophrenia**: Temporal prediction deficits
      - Dysregulated dopamine → aberrant prediction errors
      - Delusions: False predictions about causality/timing

    - **Autism**: Atypical temporal prediction
      - Sensory hypersensitivity: Prediction failure?
      - Preference for predictability, routine

    **Interventions**:

    - **Rhythmic Training**: Music, dance → ↑ temporal prediction
    - **Motor Sequence Learning**: Repeated timing → cerebellar plasticity
    - **Temporal Cueing Training**: Improve temporal attention
    - **Pharmacological**: L-DOPA (Parkinson's - TD learning)

    **Decay** (60 min): Temporal prediction accuracy stable but degrades with fatigue.
    Restored by rest, rhythmic stimulation, dopamine.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 60 minutes
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["temporal_prediction", "anticipatory_timing", "cerebellum", "TD_error"],
    metadata: %{
      category: "prediction",
      brain_regions: [
        "cerebellum_purkinje_forward_model_prediction_error",
        "climbing_fibers_timing_error_teaching_signal",
        "striatum_dopamine_TD_temporal_difference_learning",
        "SMA_pre_SMA_motor_timing_CNV_preparation",
        "dlPFC_working_memory_temporal_rules",
        "ACC_monitoring_temporal_prediction_errors"
      ],
      neurotransmitters: [
        "dopamine_phasic_TD_error_signal_schultz",
        "dopamine_unpredicted_reward_burst",
        "dopamine_predicted_reward_to_cue",
        "dopamine_omitted_reward_dip",
        "acetylcholine_temporal_attention_uncertainty_nicotine"
      ],
      theories: [
        "predictive_coding_friston_2005_prediction_error",
        "temporal_difference_TD_learning_sutton_barto",
        "cerebellar_forward_model_eyeblink_conditioning",
        "hazard_function_conditional_probability_foreperiod"
      ],
      temporal_cueing: [
        "rhythmic_cueing_1Hz_entrainment_RT_30_50ms",
        "symbolic_cueing_valid_50_100ms_benefit",
        "hazard_function_foreperiod_RT_decreases"
      ],
      expectation_types: [
        "explicit_conscious_aware_dlPFC_working_memory",
        "implicit_learned_regularities_no_awareness_cerebellum_BG"
      ],
      measurement: [
        "foreperiod_paradigm_warning_variable_delay_target",
        "temporal_orienting_coull_nobre_1998_valid_invalid",
        "synchronization_continuation_tap_metronome_internal_clock",
        "eyeblink_conditioning_CS_US_delay_anticipatory_percent"
      ],
      clinical: [
        "cerebellar_lesions_no_anticipatory_eyeblink_ataxia",
        "parkinsons_impaired_TD_learning_dopamine_depletion",
        "schizophrenia_aberrant_prediction_errors_delusions",
        "autism_atypical_prediction_sensory_hypersensitivity"
      ],
      interventions: [
        "rhythmic_training_music_dance_prediction",
        "motor_sequence_learning_cerebellar_plasticity",
        "temporal_cueing_training_attention",
        "L_DOPA_parkinsons_TD_learning"
      ]
    }
  )

  defresonance(:temporal_prediction,
    influences: [
      # Prediction → anticipatory motor preparation
      {:motor_preparation, 0.7, delay: 0},
      # Prediction → attention (temporal orienting)
      {:selective_attention, 0.6, delay: 30},
      # Prediction → dopamine (prediction error learning)
      {:dopamine_level, 0.5, delay: 0},
      # Prediction → planning (future preparation)
      {:planning, 0.6, delay: 60}
    ]
  )

  defmodality(:temporal_binding,
    layer: :l8_temporal,
    name: "Temporal Binding (Causality Perception)",
    description: """
    Ability to bind events occurring close in time as causally related.
    Range: 0.0 (no temporal integration) to 1.0 (perfect causal binding).

    **Intentional Binding** (Haggard et al., 2002; Libet et al., 1983):

    - **Definition**: Actions and outcomes perceived closer in time than they are
    - **Action binding**: Voluntary action perceived later (shifted toward effect)
    - **Outcome binding**: Effect perceived earlier (shifted toward action)
    - **Binding window**: ~250-500ms (maximal causal integration)

    **Neural Mechanisms** (Haggard & Clark, 2003; Stetson et al., 2006):

    - **Supplementary Motor Area (SMA)**: Agency, intentional binding
      - Pre-SMA: Action-outcome prediction
      - Lesions: Reduced intentional binding (alien hand syndrome)

    - **Posterior Parietal Cortex (PPC)**: Multisensory temporal integration
      - Temporal binding window: ~200-400ms
      - Audio-visual integration (McGurk effect)
      - Lesions: Widened temporal binding window (poor integration)

    - **Superior Temporal Sulcus (STS)**: Biological motion, causality
      - Causal launch perception (Michotte, 1946)
      - Temporal contiguity detection

    - **Prefrontal Cortex**: Explicit causal reasoning
      - dlPFC: Causal inference, temporal contingency
      - Ventromedial PFC: Value-based causal learning

    **Temporal Binding Window**:

    - **Optimal binding**: 0-200ms (nearly simultaneous)
    - **Strong binding**: 200-500ms (clear causal link)
    - **Weak binding**: 500-1000ms (ambiguous causality)
    - **No binding**: >1000ms (events perceived as separate)

    **Multisensory Temporal Integration**:

    1. **Audio-Visual Binding**:
       - Flash-beep illusion (Shams et al., 2000)
       - 1 flash + 2 beeps → perceive 2 flashes (if <100ms apart)
       - Temporal window: ~200ms

    2. **Motor-Sensory Binding** (Intentional binding):
       - Button press → tone (250ms delay)
       - Perceived interval: ~180ms (70ms compression)
       - Mechanism: Efference copy, forward model

    3. **Speech Perception**:
       - McGurk effect: Lip movements + sound → fused percept
       - Temporal window: ~240ms
       - Asynchrony >240ms → audio-visual mismatch detected

    **Factors Affecting Temporal Binding**:

    - **Causality**: Causal events bound more tightly
      - A causes B → temporal compression
      - A unrelated to B → accurate timing

    - **Agency**: Own actions bound to outcomes
      - Voluntary action → strong binding
      - Passive movement → weak binding

    - **Attention**: Attended events bound more precisely
      - Divided attention → wider temporal window

    - **Stimulus Modality**:
      - Auditory-visual: ~200ms window
      - Tactile-visual: ~100ms window
      - Auditory-tactile: ~50ms window

    **Neurotransmitter Systems**:

    - **Dopamine**: Action-outcome binding, agency
      - Phasic dopamine: Reinforces causal associations
      - Schizophrenia (↑ striatal DA): Aberrant causal binding (delusions)

    - **Glutamate**: Temporal integration, binding
      - NMDA receptors: Coincidence detection (Hebbian learning)
      - "Neurons that fire together, wire together"

    **Measurement**:

    1. **Intentional Binding Paradigm** (Haggard et al., 2002):
       - Baseline: Judge time of action (button press)
       - Baseline: Judge time of outcome (tone)
       - Binding: Judge time of action + outcome together
       - Binding magnitude: (Baseline - Binding) time shift

    2. **Temporal Order Judgment (TOJ)**:
       - Two stimuli (A, B) separated by 0-500ms
       - "Which came first?"
       - Simultaneity window: Range where "simultaneous" reported

    3. **Synchrony Judgment**:
       - "Were A and B simultaneous?"
       - Binding window: Range of asynchrony accepted as simultaneous

    4. **Flash-Beep Illusion**:
       - 1 flash + 2 beeps (0-300ms separation)
       - Report: How many flashes seen?
       - Illusion strength: % trials reporting 2 flashes

    **Clinical Relevance**:

    - **Schizophrenia**: Aberrant temporal binding
      - Widened temporal binding window
      - Hyper-binding: Unrelated events perceived as causal (delusions)
      - Reduced intentional binding (agency deficits)

    - **Autism Spectrum**: Atypical temporal binding
      - Narrowed temporal binding window (rigidity)
      - Poor multisensory integration
      - Sensory hypersensitivity (binding failures)

    - **Parietal Lesions**: Impaired multisensory binding
      - Widened temporal binding window
      - Audio-visual desynchronization

    **Interventions**:

    - **Multisensory Training**: Improve temporal integration precision
    - **Agency Training**: Motor-outcome contingency practice
    - **Temporal Recalibration**: Repeated exposure to temporal offsets
      - Brain adapts to consistent delays (lag adaptation)

    **Decay** (30 min): Temporal binding precision degrades with time-on-task.
    Restored by breaks, recalibration (feedback).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 30 minutes (fast decay - precise temporal integration fatigues)
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["temporal_binding", "intentional_binding", "causality", "multisensory"],
    metadata: %{
      category: "prediction",
      brain_regions: [
        "SMA_pre_SMA_agency_intentional_binding_action_outcome",
        "PPC_posterior_parietal_multisensory_temporal_integration",
        "STS_superior_temporal_sulcus_biological_motion_causality",
        "dlPFC_causal_inference_temporal_contingency",
        "vmPFC_value_based_causal_learning"
      ],
      neurotransmitters: [
        "dopamine_phasic_action_outcome_reinforcement_causal",
        "dopamine_schizophrenia_high_striatal_aberrant_binding_delusions",
        "glutamate_NMDA_coincidence_detection_hebbian"
      ],
      intentional_binding: [
        "haggard_2002_actions_outcomes_closer_than_actual",
        "action_binding_voluntary_perceived_later_toward_effect",
        "outcome_binding_effect_perceived_earlier_toward_action",
        "binding_window_250_500ms_maximal_causal_integration"
      ],
      temporal_windows: [
        "optimal_0_200ms_nearly_simultaneous",
        "strong_200_500ms_clear_causal",
        "weak_500_1000ms_ambiguous",
        "no_binding_gt_1000ms_separate_events"
      ],
      multisensory: [
        "audio_visual_200ms_flash_beep_illusion",
        "motor_sensory_intentional_binding_efference_copy",
        "speech_mcgurk_240ms_lip_sound_fused",
        "tactile_visual_100ms_auditory_tactile_50ms"
      ],
      measurement: [
        "intentional_binding_haggard_2002_time_shift",
        "TOJ_temporal_order_judgment_which_first",
        "synchrony_judgment_were_simultaneous",
        "flash_beep_illusion_1_flash_2_beeps_report_flashes"
      ],
      clinical: [
        "schizophrenia_widened_window_hyper_binding_delusions",
        "autism_narrowed_window_poor_multisensory_hypersensitivity",
        "parietal_lesions_impaired_binding_desynchronization"
      ],
      interventions: [
        "multisensory_training_precision_integration",
        "agency_training_motor_outcome_contingency",
        "temporal_recalibration_lag_adaptation_exposure"
      ]
    }
  )

  defresonance(:temporal_binding,
    influences: [
      # Binding → causality perception
      {:causality_perception, 0.8, delay: 0},
      # Binding → sense of agency
      {:sense_of_agency, 0.7, delay: 0},
      # Binding → multisensory integration
      {:multisensory_integration, 0.7, delay: 30},
      # Binding → attention (precise timing)
      {:selective_attention, 0.5, delay: 30}
    ]
  )

  # ==========================================================================
  # ORIENTATION MODALITIES
  # ==========================================================================

  defmodality(:past_orientation,
    layer: :l8_temporal,
    name: "Past Orientation (Retrospection)",
    description: """
    Mental focus on past events, memories, and retrospective thinking.
    Range: 0.0 (no past focus, complete amnesia) to 1.0 (excessive rumination).

    **Episodic Memory Retrieval** (Tulving, 1983; Conway, 2005):

    - **Autonoetic consciousness**: Re-experiencing the past ("mental time travel")
    - **Episodic details**: What, where, when (WWW)
    - **Subjective recollection**: Vivid sensory details, emotions
    - **Temporal context**: When did event occur? (temporal tag)

    **Neural Architecture** (Buckner & Carroll, 2007; Addis et al., 2007):

    - **Hippocampus**: Episodic memory retrieval, pattern completion
      - CA3 auto-associative network: Retrieval from partial cues
      - CA1: Temporal context reinstatement
      - Lesions: Impaired episodic retrieval (retrograde amnesia)

    - **Medial Prefrontal Cortex (mPFC)**: Autobiographical memory
      - Ventromedial PFC: Self-referential past memories
      - Schema integration: Past events in life narrative

    - **Posterior Cingulate Cortex (PCC)**: Default mode network hub
      - Retrieval of autobiographical memories
      - Scene construction (spatial context)

    - **Lateral Temporal Cortex**: Semantic memory, knowledge
      - Conceptual information about past

    - **Default Mode Network (DMN)**: Core network for past retrieval
      - mPFC, PCC, angular gyrus, hippocampus
      - Active during rest, mind-wandering (often past-focused)

    **Types of Past Orientation**:

    1. **Episodic Retrieval**: Specific past events
       - "What did I have for breakfast yesterday?"
       - Hippocampus-dependent, rich details

    2. **Semantic Retrieval**: General knowledge from past
       - "What is the capital of France?" (learned in past)
       - Temporal cortex-dependent, no temporal context

    3. **Rumination** (Nolen-Hoeksema, 1991):
       - **Depressive rumination**: Repetitive negative past focus
       - "Why did X happen to me?" (unanswerable questions)
       - Maladaptive: ↑ depression, ↓ problem-solving
       - Brain: ↑ DMN activity, ↓ PFC control

    4. **Reminiscence**: Positive past reflection (adaptive)
       - Life review in older adults
       - Social bonding (shared memories)

    **Neurotransmitter Systems**:

    - **Acetylcholine**: Hippocampal retrieval, encoding/retrieval mode
      - High ACh: Encoding mode (new learning)
      - Low ACh: Retrieval mode (recall past)
      - Cholinesterase inhibitors (donepezil): ↑ retrieval in Alzheimer's

    - **Norepinephrine**: Emotional memory retrieval
      - Amygdala-hippocampus: Emotional enhancement of memory
      - Flashbulb memories: Vivid recall of emotional events

    **Measurement**:

    1. **Autobiographical Memory Interview (AMI)**:
       - Childhood, early adult, recent memories
       - Episodic vs semantic scores

    2. **Temporal Orientation**:
       - "What is today's date?"
       - "What year is it?"
       - Mini-Mental State Exam (MMSE) temporal items

    3. **Past/Present/Future Task**:
       - Generate memories (past), current experiences (present), future plans
       - Count thoughts in each temporal orientation

    4. **Ruminative Response Scale (RRS)**:
       - Questionnaire: Frequency of ruminative thinking
       - Brooding vs reflective rumination

    **Individual Differences**:

    - **High past orientation**: Depression (rumination), PTSD (intrusive memories), nostalgia
    - **Low past orientation**: Amnesia, dementia, severe ADHD (temporal myopia)
    - **Aging**: ↑ reminiscence, ↓ episodic detail (gist-based)

    **Clinical Relevance**:

    - **Depression**: Excessive rumination (maladaptive past focus)
      - Negative past memories overaccessible
      - Difficulty disengaging from past failures
      - Treatment: Mindfulness, cognitive restructuring

    - **PTSD**: Intrusive past memories (re-experiencing)
      - Hyperaccessibility of traumatic memory
      - Amygdala hyperactivity, hippocampal underactivity
      - Treatment: Prolonged exposure, EMDR

    - **Alzheimer's Disease**: Impaired episodic past retrieval
      - Hippocampal degeneration
      - Temporal gradient: Recent memories lost first

    **Interventions**:

    - **Mindfulness**: ↓ rumination, ↑ present focus
    - **Reminiscence Therapy**: Structured past recall (older adults)
    - **Cognitive Restructuring**: Reframe negative past interpretations
    - **Temporal Distancing**: "How will I feel about this in 10 years?"

    **Decay** (60 min): Past orientation naturally fluctuates (mind-wandering cycles).
    Restored by retrieval cues, reminiscence.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 60 minutes (moderate decay)
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["past_orientation", "retrospection", "rumination", "episodic_memory"],
    metadata: %{
      category: "orientation",
      brain_regions: [
        "hippocampus_CA3_pattern_completion_retrieval",
        "hippocampus_CA1_temporal_context_reinstatement",
        "mPFC_ventromedial_autobiographical_memory_self",
        "PCC_posterior_cingulate_DMN_hub_scene_construction",
        "lateral_temporal_cortex_semantic_knowledge",
        "DMN_default_mode_network_mPFC_PCC_angular_gyrus"
      ],
      neurotransmitters: [
        "acetylcholine_high_encoding_low_retrieval_mode",
        "acetylcholine_donepezil_retrieval_alzheimers",
        "norepinephrine_emotional_memory_retrieval_amygdala_hippocampus"
      ],
      types: [
        "episodic_retrieval_specific_events_hippocampus_rich_details",
        "semantic_retrieval_general_knowledge_temporal_cortex_no_context",
        "rumination_depressive_repetitive_negative_maladaptive_DMN",
        "reminiscence_positive_life_review_older_adults_adaptive"
      ],
      autonoetic_consciousness: "tulving_1983_re_experiencing_mental_time_travel_WWW",
      measurement: [
        "AMI_autobiographical_memory_interview_childhood_adult_recent",
        "temporal_orientation_date_year_MMSE",
        "past_present_future_task_count_thoughts",
        "RRS_ruminative_response_scale_brooding_reflective"
      ],
      clinical: [
        "depression_excessive_rumination_negative_past_overaccessible",
        "PTSD_intrusive_memories_re_experiencing_amygdala",
        "alzheimers_impaired_episodic_hippocampal_recent_lost_first"
      ],
      interventions: [
        "mindfulness_decrease_rumination_increase_present",
        "reminiscence_therapy_structured_recall_older_adults",
        "cognitive_restructuring_reframe_negative_past",
        "temporal_distancing_10_years_future_perspective"
      ]
    }
  )

  defresonance(:past_orientation,
    influences: [
      # Past → episodic memory (immediate)
      {:episodic_memory, 0.8, delay: 0},
      # Past → rumination (if excessive)
      {:rumination, 0.7, delay: 30},
      # Past → present orientation down (inverse)
      {:present_orientation, -0.6, delay: 0},
      # Past → future orientation down (inverse)
      {:future_orientation, -0.5, delay: 30},
      # Past → depression (if rumination)
      {:depressive_mood, 0.4, delay: 60}
    ]
  )

  defmodality(:present_orientation,
    layer: :l8_temporal,
    name: "Present Orientation (Mindfulness)",
    description: """
    Mental focus on current moment, present awareness, and mindfulness.
    Range: 0.0 (complete dissociation from present) to 1.0 (perfect mindful awareness).

    **Mindfulness Definition** (Kabat-Zinn, 1994; Bishop et al., 2004):

    - **Present-moment awareness**: Attention to here-and-now
    - **Non-judgmental**: Accepting experience without evaluation
    - **Sustained attention**: Maintaining present focus
    - **Meta-awareness**: Noticing when mind wanders, returning to present

    **Neural Architecture** (Hölzel et al., 2011; Tang et al., 2015):

    - **Anterior Cingulate Cortex (ACC)**: Monitoring, attention regulation
      - Conflict detection: Notice mind-wandering
      - 8-week MBSR → ↑ ACC gray matter density

    - **Insula**: Interoceptive awareness, body sensations
      - Anterior insula: Present-moment bodily states
      - Meditation practitioners: ↑ insula thickness

    - **Prefrontal Cortex**: Attention control, meta-awareness
      - dlPFC: Sustain present focus
      - mPFC: Self-referential processing (reduced in mindfulness)

    - **Posterior Cingulate Cortex (PCC)**: DMN deactivation
      - High PCC activity: Mind-wandering (past/future)
      - Mindfulness: ↓ PCC activity (↓ mind-wandering)

    - **Hippocampus**: Present-moment context encoding
      - 8-week MBSR → ↑ hippocampal gray matter

    **Present-Moment Awareness Components**:

    1. **Attention to Breath**: Anchor to present
       - Breath sensations: Nostrils, chest, abdomen
       - Return attention when mind wanders

    2. **Body Scan**: Systematic attention to body parts
       - Non-judgmental observation of sensations
       - Interoceptive awareness training

    3. **Open Monitoring**: Choiceless awareness
       - Observe whatever arises (thoughts, sensations, sounds)
       - No selective focus, accept all experience

    4. **Mindful Movement**: Yoga, tai chi, walking meditation
       - Attention to physical sensations during movement

    **Neurotransmitter Systems**:

    - **Serotonin**: Present-moment well-being, acceptance
      - ↑ serotonin: Contentment with present
      - SSRIs: May ↑ present-orientation (reduce rumination)

    - **GABA**: Anxiolytic, present-moment calm
      - Meditation → ↑ GABA (thalamic GABA 27% increase)
      - Reduces past (rumination) and future (worry) focus

    - **Endogenous Opioids**: Reward for present awareness
      - Pleasant present-moment experiences
      - Flow states: Intrinsic reward

    **Measurement**:

    1. **Mindful Attention Awareness Scale (MAAS)** (Brown & Ryan, 2003):
       - 15 items: "I find it difficult to stay focused on present"
       - Higher score: Greater mindfulness

    2. **Five Facet Mindfulness Questionnaire (FFMQ)**:
       - Observing, describing, acting with awareness, non-judging, non-reactivity
       - 39 items

    3. **Experience Sampling**: Random prompts throughout day
       - "What are you thinking about right now?"
       - Present vs past vs future thoughts

    4. **Breath Counting Task**:
       - Count 1-9 breaths, report count
       - Accuracy: Present-moment attention
       - Errors: Mind-wandering

    **Benefits of Present Orientation**:

    - **Reduced rumination**: ↓ depression, anxiety
    - **Improved attention**: ↑ sustained attention, ↓ mind-wandering
    - **Emotional regulation**: ↑ acceptance, ↓ reactivity
    - **Stress reduction**: ↓ cortisol, ↑ relaxation response
    - **Well-being**: ↑ life satisfaction, positive affect

    **Individual Differences**:

    - **High present**: Meditators, athletes (flow), performers (stage presence)
    - **Low present**: Dissociation, ADHD, depression (rumination), anxiety (worry)
    - **Trait mindfulness**: Stable individual difference (40-50% heritable)

    **Clinical Relevance**:

    - **Depression**: Low present, high rumination
      - MBCT (Mindfulness-Based Cognitive Therapy): ↓ relapse 40-50%

    - **Anxiety**: Low present, high worry (future-focused)
      - MBSR (Mindfulness-Based Stress Reduction): ↓ anxiety

    - **ADHD**: Impaired sustained present attention
      - Mindfulness training: ↑ attention, ↓ impulsivity

    - **PTSD**: Dissociation, flashbacks (past intrusion)
      - Grounding techniques: Return to present sensory experience

    **Interventions**:

    - **MBSR** (Mindfulness-Based Stress Reduction): 8-week, 2.5 hours/week
      - Body scan, sitting meditation, yoga
      - ↑ present-orientation, ↓ stress

    - **MBCT** (Mindfulness-Based Cognitive Therapy):
      - MBSR + cognitive therapy for depression
      - ↓ rumination, ↓ relapse

    - **Loving-Kindness Meditation**: Present-focused compassion
      - ↑ positive emotions, ↑ social connection

    **Decay** (30 min): Present-orientation naturally fluctuates (mind wanders ~30-50% of time).
    Restored by mindfulness practice, grounding techniques.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 30 minutes (fast decay - mind naturally wanders)
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["present_orientation", "mindfulness", "awareness", "meditation"],
    metadata: %{
      category: "orientation",
      brain_regions: [
        "ACC_anterior_cingulate_monitoring_attention_regulation",
        "insula_anterior_interoceptive_awareness_body_sensations",
        "dlPFC_sustain_present_focus_meta_awareness",
        "mPFC_self_referential_reduced_mindfulness",
        "PCC_posterior_cingulate_DMN_deactivation_mind_wandering",
        "hippocampus_present_context_encoding_MBSR_increase"
      ],
      neurotransmitters: [
        "serotonin_present_well_being_acceptance_SSRIs_rumination",
        "GABA_anxiolytic_calm_meditation_thalamic_27_percent_increase",
        "endogenous_opioids_reward_pleasant_present_flow"
      ],
      components: [
        "attention_to_breath_anchor_present_nostrils_chest_abdomen",
        "body_scan_systematic_attention_interoceptive",
        "open_monitoring_choiceless_awareness_observe_all",
        "mindful_movement_yoga_tai_chi_walking_sensation"
      ],
      mindfulness_definition:
        "kabat_zinn_1994_present_moment_non_judgmental_sustained_meta_awareness",
      measurement: [
        "MAAS_mindful_attention_awareness_scale_brown_ryan_2003_15_items",
        "FFMQ_five_facet_39_items_observing_describing_awareness",
        "experience_sampling_random_prompts_what_thinking",
        "breath_counting_task_1_9_accuracy_mind_wandering"
      ],
      benefits: [
        "reduced_rumination_decrease_depression_anxiety",
        "improved_attention_sustained_decrease_mind_wandering",
        "emotional_regulation_acceptance_decrease_reactivity",
        "stress_reduction_decrease_cortisol_relaxation_response",
        "well_being_life_satisfaction_positive_affect"
      ],
      clinical: [
        "depression_low_present_MBCT_decrease_relapse_40_50_percent",
        "anxiety_low_present_high_worry_MBSR_decrease",
        "ADHD_impaired_sustained_mindfulness_increase_attention",
        "PTSD_dissociation_flashbacks_grounding_present_sensory"
      ],
      interventions: [
        "MBSR_8_week_2_5_hours_body_scan_sitting_yoga",
        "MBCT_MBSR_plus_cognitive_therapy_depression_relapse",
        "loving_kindness_meditation_present_compassion_positive_social"
      ]
    }
  )

  defresonance(:present_orientation,
    influences: [
      # Present → mindfulness (immediate)
      {:mindfulness, 0.9, delay: 0},
      # Present → attention (sustained)
      {:sustained_attention, 0.7, delay: 0},
      # Present → rumination down (inverse)
      {:rumination, -0.7, delay: 30},
      # Present → worry down (inverse)
      {:worry, -0.7, delay: 30},
      # Present → past orientation down
      {:past_orientation, -0.5, delay: 0},
      # Present → future orientation down
      {:future_orientation, -0.5, delay: 0}
    ]
  )

  defmodality(:future_orientation,
    layer: :l8_temporal,
    name: "Future Orientation (Prospection)",
    description: """
    Mental focus on future events, planning, and prospective thinking.
    Range: 0.0 (no future focus, temporal myopia) to 1.0 (excessive worry about future).

    **Episodic Future Thinking** (Atance & O'Neill, 2001; Schacter et al., 2007):

    - **Definition**: Pre-experiencing possible future events
    - **Mental time travel**: Project self into future scenarios
    - **Constructive simulation**: Build future scenarios from past details
    - **Autonoetic consciousness**: Subjective sense of pre-experiencing

    **Neural Architecture** (Addis et al., 2007; Buckner & Carroll, 2007):

    - **Hippocampus**: Future event construction (scene assembly)
      - Recombines past details into novel future scenarios
      - Lesions: Impaired future imagination (same as episodic past deficit)
      - Hippocampal amnesia: Cannot imagine future (Hassabis et al., 2007)

    - **Medial Prefrontal Cortex (mPFC)**: Self-projection into future
      - Ventromedial PFC: Imagining personal future
      - Dorsomedial PFC: Future planning, goal representation

    - **Posterior Cingulate Cortex (PCC)**: Scene construction
      - Spatial framework for future events

    - **Lateral Temporal Cortex**: Semantic scaffolding
      - Conceptual knowledge about future contexts

    - **Default Mode Network (DMN)**: Core network for future simulation
      - Same network as past retrieval (common construction process)

    - **Dorsolateral PFC (dlPFC)**: Executive future planning
      - Sequential planning, goal pursuit
      - Working memory for future goals

    **Types of Future Orientation**:

    1. **Episodic Future Thinking**: Specific personal future events
       - "Imagine your next birthday party in detail"
       - Rich phenomenology (sensory details, emotions)

    2. **Semantic Future Thinking**: General future knowledge
       - "What will happen when I graduate?"
       - Conceptual, no vivid imagery

    3. **Planning**: Strategic organization of future actions
       - Goal-directed, sequential steps
       - dlPFC-dependent

    4. **Worry** (Borkovec et al., 1998):
       - **Anxious future focus**: Repetitive negative future scenarios
       - "What if X bad thing happens?"
       - Maladaptive: ↑ anxiety, ↓ problem-solving
       - Brain: ↑ DMN, ↓ PFC control (similar to rumination)

    5. **Prospective Memory**: Remembering to do future actions
       - "Remember to call Mom tomorrow"
       - Event-based (cue-triggered) vs time-based (self-initiated)

    **Neurotransmitter Systems**:

    - **Dopamine**: Future-oriented motivation, reward prediction
      - Ventral tegmental area (VTA) → PFC: Future reward representation
      - Temporal discounting: Prefer immediate over delayed rewards
      - Low dopamine (ADHD, Parkinson's): Steep discounting (temporal myopia)

    - **Norepinephrine**: Worry, anxious future focus
      - ↑ NE: Hypervigilance to future threats
      - Anxiety: Excessive future-oriented arousal

    **Temporal Discounting** (Ainslie, 1975; Madden & Bickel, 2010):

    - **Hyperbolic discounting**: Value = Amount / (1 + k × Delay)
    - **k parameter**: Discounting rate (impatience)
    - High k: Steep discounting (impulsive, present-biased)
    - Low k: Shallow discounting (patient, future-oriented)
    - ADHD, addiction: Very high k (temporal myopia)

    **Measurement**:

    1. **Future Fluency Task**:
       - "Generate as many future events as possible in 5 minutes"
       - Count: Number of distinct future events

    2. **Episodic Future Thinking Interview**:
       - "Describe your next vacation in detail"
       - Score phenomenology: Sensory details, vividness

    3. **Delay Discounting Task**:
       - "$50 now or $100 in 1 week?" (repeated with varying delays/amounts)
       - Estimate k parameter (discounting rate)

    4. **Penn State Worry Questionnaire (PSWQ)**:
       - 16 items: Frequency and uncontrollability of worry
       - Higher score: Excessive future-focused anxiety

    5. **Prospective Memory Tasks**:
       - Event-based: "Press button when you see word BLUE"
       - Time-based: "Remind me in 10 minutes"

    **Individual Differences**:

    - **High future**: Planners, goal-oriented, high conscientiousness, anxiety (worry)
    - **Low future**: ADHD (temporal myopia), impulsivity, addiction, amnesia
    - **Cultural**: Western (individualistic) → more future-oriented
      - Eastern (collectivist) → more past-oriented (tradition)

    **Clinical Relevance**:

    - **Anxiety Disorders**: Excessive worry (maladaptive future focus)
      - Catastrophizing: Imagining worst-case scenarios
      - Treatment: CBT (challenge catastrophic thoughts), mindfulness

    - **ADHD**: Temporal myopia (poor future thinking)
      - Steep temporal discounting, impulsive choices
      - Methylphenidate: ↓ discounting, ↑ future orientation

    - **Depression**: Reduced future thinking (anhedonia)
      - Cannot imagine positive future
      - Hopelessness: Negative future expectations
      - Treatment: Goal-setting, behavioral activation

    - **Alzheimer's/Amnesia**: Impaired future imagination
      - Hippocampal damage → cannot construct future scenarios

    **Interventions**:

    - **Episodic Future Thinking Training**: Practice imagining positive future
      - ↓ temporal discounting, ↑ healthy choices
      - Weight loss: Imagine future healthy self

    - **Implementation Intentions**: Specific future plans
      - "When X happens, I will do Y"
      - ↑ goal achievement (Gollwitzer, 1999)

    - **Goal-Setting**: SMART goals (Specific, Measurable, Achievable, Relevant, Time-bound)
      - ↑ future-orientation, ↑ motivation

    - **Cognitive Restructuring**: Challenge catastrophic future thoughts (worry)
      - "What evidence for/against worst-case scenario?"

    **Decay** (60 min): Future-orientation fluctuates naturally (mind-wandering cycles).
    Restored by planning, goal-setting, future cues.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 60 minutes
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["future_orientation", "prospection", "planning", "episodic_future_thinking"],
    metadata: %{
      category: "orientation",
      brain_regions: [
        "hippocampus_future_event_construction_scene_assembly_recombine",
        "mPFC_ventromedial_self_projection_personal_future",
        "mPFC_dorsomedial_planning_goal_representation",
        "PCC_posterior_cingulate_scene_construction_spatial",
        "lateral_temporal_cortex_semantic_scaffolding_future_contexts",
        "DMN_default_mode_network_same_as_past_construction",
        "dlPFC_executive_planning_sequential_goal_pursuit"
      ],
      neurotransmitters: [
        "dopamine_VTA_PFC_future_reward_motivation_temporal_discounting",
        "dopamine_low_ADHD_parkinsons_steep_discounting_myopia",
        "norepinephrine_worry_anxious_future_hypervigilance_threat"
      ],
      types: [
        "episodic_future_thinking_specific_personal_vivid_rich_phenomenology",
        "semantic_future_thinking_general_conceptual_no_vivid",
        "planning_strategic_sequential_goal_directed_dlPFC",
        "worry_anxious_repetitive_negative_scenarios_maladaptive_DMN",
        "prospective_memory_remember_to_do_event_based_time_based"
      ],
      episodic_future_thinking:
        "atance_2001_schacter_2007_pre_experiencing_mental_time_travel_constructive_simulation",
      temporal_discounting:
        "hyperbolic_value_amount_over_1_plus_k_delay_high_k_impulsive_low_k_patient",
      measurement: [
        "future_fluency_task_generate_events_5_minutes_count",
        "episodic_future_thinking_interview_describe_vacation_phenomenology",
        "delay_discounting_task_50_now_or_100_in_1_week_k_parameter",
        "PSWQ_penn_state_worry_questionnaire_16_items_frequency",
        "prospective_memory_event_based_BLUE_time_based_10_minutes"
      ],
      clinical: [
        "anxiety_excessive_worry_catastrophizing_CBT_mindfulness",
        "ADHD_temporal_myopia_steep_discounting_methylphenidate",
        "depression_reduced_future_anhedonia_hopelessness_goal_setting",
        "alzheimers_amnesia_impaired_imagination_hippocampal"
      ],
      interventions: [
        "episodic_future_thinking_training_positive_decrease_discounting",
        "implementation_intentions_when_X_then_Y_gollwitzer_1999",
        "SMART_goals_specific_measurable_achievable_relevant_time_bound",
        "cognitive_restructuring_challenge_catastrophic_worry"
      ]
    }
  )

  defresonance(:future_orientation,
    influences: [
      # Future → planning (immediate)
      {:planning, 0.8, delay: 0},
      # Future → goal-directed behavior
      {:goal_directed_behavior, 0.7, delay: 30},
      # Future → worry (if excessive)
      {:worry, 0.6, delay: 30},
      # Future → present orientation down (inverse)
      {:present_orientation, -0.5, delay: 0},
      # Future → past orientation down (inverse)
      {:past_orientation, -0.4, delay: 0},
      # Future → motivation (dopamine)
      {:intrinsic_motivation, 0.6, delay: 60}
    ]
  )
end
