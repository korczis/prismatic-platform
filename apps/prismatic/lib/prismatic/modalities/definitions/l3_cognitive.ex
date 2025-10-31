defmodule Prismatic.Modalities.Definitions.L3Cognitive do
  @moduledoc """
  Layer 3: Cognitive Modalities (15 modalities)

  Cognitive state variables representing information processing, attention,
  memory, reasoning, and meta-cognitive functions. These modalities bridge
  biological/affective states (L1-L2) and higher-level behaviors.

  ## Theoretical Framework

  Based on:
  - **Cognitive Load Theory** (Sweller) - Working memory capacity limits
  - **Attention Control Theory** (Eysenck & Derakshan) - Attentional resources
  - **Dual Process Theory** (Kahneman) - System 1 (fast/intuitive) vs System 2 (slow/analytical)
  - **Construal Level Theory** - Abstract vs concrete thinking
  - **Flow Theory** (Csikszentmihalyi) - Optimal cognitive engagement

  ## Cognitive Architecture

  ### Core Processes (5)
  - **Attention**: focus, narrowing, divided attention capacity
  - **Memory**: working memory load, recall efficiency
  - **Processing**: speed, depth, abstraction level
  - **Flexibility**: mental flexibility, cognitive switching cost
  - **Clarity**: mental clarity, cognitive fog

  ### Higher-Order Functions (5)
  - **Reasoning**: depth, mode (analytical/intuitive/creative)
  - **Problem-Solving**: mode, insight readiness
  - **Metacognition**: self-monitoring, awareness
  - **Pattern Recognition**: implicit learning, chunking
  - **Fluency**: conceptual fluency, idea generation rate

  ### Dysregulation States (5)
  - **Overload**: cognitive load exceeding capacity
  - **Rumination**: repetitive negative thinking
  - **Confusion**: disorientation, lack of understanding
  - **Fixation**: mental rigidity, narrow focus
  - **Fatigue**: mental exhaustion, resource depletion

  ## Decay Characteristics

  - **Fast Decay** (< 10 min): Attention focus, working memory load, insight readiness
  - **Medium Decay** (15-30 min): Cognitive load, processing speed, reasoning depth
  - **Slow Decay** (30-60 min): Mental flexibility, pattern recognition, fluency
  - **Very Slow** (hours): Mental clarity (linear decay)

  ## Resonance Patterns

  Cognitive modalities influence:
  - L2 Affective (anxiety ↔ cognitive load, frustration ↔ confusion)
  - L1 Biological (HRV ↔ cognitive clarity, cortisol ↔ reasoning depth)
  - L4 Social (theory of mind ↔ metacognition)
  - Other L3 Cognitive (attention → memory, clarity → reasoning)
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # ATTENTION PROCESSES
  # ==========================================================================

  defmodality(:attention_focus,
    layer: :l3_cognitive,
    name: "Attention Focus",
    description: """
    Degree of sustained, selective attention on current task or stimulus.
    Range: 0.0 (completely distracted) to 1.0 (laser focus).

    **Neuroscience**: Reflects dorsolateral prefrontal cortex (DLPFC) and
    anterior cingulate cortex (ACC) activity. Regulated by norepinephrine
    from locus coeruleus.

    **Fast Decay** (10 min half-life): Attention naturally wanders without
    active maintenance or stimulus salience. Matches research on mind-wandering
    frequency (~15-20% of waking hours, accelerating when unstimulated).

    **Influenced By**: Task engagement, caffeine, stress, sleep quality, interest level.
    **Measured By**: Reaction time variability, task performance consistency, eye tracking.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 10 minutes
    decay_params: %{half_life: 600},
    unit: "concentration",
    tags: ["attention", "executive_function", "prefrontal"],
    metadata: %{
      brain_regions: ["dlpfc", "acc", "parietal_cortex"],
      neurotransmitters: ["norepinephrine", "dopamine"],
      clinical_relevance: ["adhd", "attention_disorders"],
      performance_impact: "high"
    }
  )

  defresonance(:attention_focus,
    influences: [
      # Focus → effective WM capacity
      {:working_memory_load, 0.5, delay: 0},
      # Focus → clarity (30s)
      {:cognitive_clarity, 0.6, delay: 30},
      # Focus → performance (immediate)
      {:task_performance, 0.7, delay: 0},
      # Focus suppresses mind-wandering
      {:mind_wandering, -0.8, delay: 0},
      # Focus → distraction resistance
      {:distraction_susceptibility, -0.6, delay: 0},
      # Focus → processing speed
      {:information_processing_speed, 0.4, delay: 30}
    ]
  )

  defmodality(:attention_narrowing,
    layer: :l3_cognitive,
    name: "Attention Narrowing",
    description: """
    Degree of attentional focus constriction vs breadth.
    Range: 0.0 (broad, panoramic attention) to 1.0 (tunnel vision).

    **Function**: Inverted-U relationship with performance. Moderate narrowing
    enhances task focus; excessive narrowing causes tunnel vision and missed
    peripheral information.

    **Stress Response**: Increases with anxiety/fear (adaptive for threat focus,
    maladaptive for complex problem-solving requiring broad perspective).

    **Decay** (15 min): Returns to baseline attentional breadth after stressor removal.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.4},
    decay: :exponential,
    # 15 minutes
    decay_params: %{half_life: 900},
    unit: "breadth_restriction",
    tags: ["attention", "stress_response", "tunnel_vision"],
    metadata: %{
      optimal_range: %{min: 0.3, max: 0.6},
      performance_curve: "inverted_u",
      threat_related: true
    }
  )

  defresonance(:attention_narrowing,
    influences: [
      # Narrowing → creativity down (1 min)
      {:creative_thinking, -0.5, delay: 60},
      # Narrowing → peripheral down
      {:peripheral_awareness, -0.7, delay: 0},
      # Narrowing → flexibility down (2 min)
      {:cognitive_flexibility, -0.4, delay: 120},
      # Narrowing → detail focus up
      {:detail_orientation, 0.6, delay: 0}
    ]
  )

  # ==========================================================================
  # MEMORY PROCESSES
  # ==========================================================================

  defmodality(:working_memory_load,
    layer: :l3_cognitive,
    name: "Working Memory Load",
    description: """
    Current cognitive load as proportion of working memory capacity.
    Range: 0.0 (no load) to 1.0 (at capacity).

    **Capacity Limit**: 7±2 chunks (Miller, 1956), revised to 4±1 chunks
    (Cowan, 2001) for novel information. Maintained by DLPFC.

    **Fast Decay** (5 min): Information decays rapidly without rehearsal.
    Matches decay rate of unrehearsed items in Brown-Peterson paradigm.

    **Overload Effects**: Load > 0.8 causes performance degradation, increased
    errors, heightened stress, difficulty forming new memories.

    **Influenced By**: Task complexity, attention focus, stress, fatigue, age.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 5 minutes (fast decay without rehearsal)
    decay_params: %{half_life: 300},
    unit: "capacity_utilization",
    tags: ["memory", "executive_function", "cognitive_load"],
    metadata: %{
      capacity_chunks: %{typical: 4, range: [3, 5]},
      overload_threshold: 0.8,
      brain_regions: ["dlpfc", "parietal_cortex"],
      theoretical_basis: "cognitive_load_theory"
    }
  )

  defresonance(:working_memory_load,
    influences: [
      # WM load → overall cognitive load
      {:cognitive_load, 0.8, delay: 0},
      # High WM load → stress (2 min)
      {:stress, 0.4, delay: 120},
      # WM load → attention capacity down
      {:attention_capacity, -0.5, delay: 0},
      # WM load → learning down (1 min)
      {:learning_efficiency, -0.6, delay: 60},
      # WM load → decision quality down
      {:decision_quality, -0.4, delay: 120}
    ]
  )

  # ==========================================================================
  # PROCESSING MODALITIES
  # ==========================================================================

  defmodality(:cognitive_clarity,
    layer: :l3_cognitive,
    name: "Cognitive Clarity",
    description: """
    Subjective sense of clear, lucid thinking vs mental fog.
    Range: 0.0 (severe brain fog) to 1.0 (crystal clear thinking).

    **Factors**: Sleep quality, hydration, glucose, stress, fatigue, time of day.

    **Linear Decay** (0.08/hour = 12.5 hours to zero): Reflects gradual
    accumulation of adenosine and homeostatic sleep pressure. Matches
    two-process model of sleep regulation (Process S).

    **Clinical Significance**: Impaired in fibromyalgia, chronic fatigue,
    long COVID, depression, sleep deprivation, dehydration.

    **Measured By**: Subjective rating, psychomotor vigilance task (PVT),
    digit symbol substitution test (DSST).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :linear,
    # Degrades 8% per hour (12.5 hours to zero)
    decay_params: %{rate: 0.08},
    unit: "clarity",
    tags: ["processing", "sleep_dependent", "subjective"],
    metadata: %{
      circadian_modulation: true,
      sleep_dependent: true,
      influenced_by: ["sleep_quality", "hydration", "blood_glucose", "cortisol"],
      clinical_conditions: ["fibromyalgia", "cfs", "long_covid"]
    }
  )

  defresonance(:cognitive_clarity,
    influences: [
      # Clarity → decision speed
      {:decision_speed, 0.6, delay: 0},
      # Clarity → reasoning depth (1 min)
      {:reasoning_depth, 0.5, delay: 60},
      # Clarity → fog (inverse)
      {:mental_fog, -0.9, delay: 0},
      # Clarity → confidence (2 min)
      {:confidence, 0.4, delay: 120},
      # Clarity → problem-solving
      {:problem_solving_quality, 0.5, delay: 60}
    ]
  )

  defmodality(:information_processing_speed,
    layer: :l3_cognitive,
    name: "Information Processing Speed",
    description: """
    Speed of cognitive operations (encoding, retrieval, comparison, decision).
    Range: 0.0 (very slow) to 1.0 (very fast).

    **Neuroscience**: Reflects white matter integrity, myelination, neural
    conduction velocity. Declines with age, impaired by sleep deprivation,
    stress, certain medications.

    **Measurement**: Simple/choice reaction time, digit symbol coding,
    trail making test A, inspection time tasks.

    **Decay** (30 min): Processing speed slows with sustained effort
    (vigilance decrement). Returns to baseline with rest.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "speed",
    tags: ["processing", "speed", "white_matter"],
    metadata: %{
      age_sensitive: true,
      brain_correlates: ["white_matter_integrity", "myelination"],
      clinical_relevance: ["ms", "tbi", "aging"]
    }
  )

  defresonance(:information_processing_speed,
    influences: [
      # Speed up → reaction time down
      {:reaction_time, -0.7, delay: 0},
      # Speed → throughput
      {:task_throughput, 0.6, delay: 0},
      # Fast processing → impatience (5 min)
      {:impatience, 0.3, delay: 300},
      # Fast processing → frustration down
      {:frustration, -0.4, delay: 0}
    ]
  )

  defmodality(:cognitive_load,
    layer: :l3_cognitive,
    name: "Cognitive Load",
    description: """
    Total cognitive effort and mental demand of current activity.
    Range: 0.0 (minimal effort) to 1.0 (maximum effort).

    **Components**:
    - **Intrinsic load**: Task complexity (material difficulty)
    - **Extraneous load**: Poor instructional design, distractions
    - **Germane load**: Effort invested in learning/schema construction

    **Cognitive Load Theory** (Sweller): Total load should not exceed working
    memory capacity (~4 chunks). Overload impairs learning and performance.

    **Decay** (10 min): Mental effort dissipates after task cessation.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.4},
    decay: :exponential,
    # 10 minutes
    decay_params: %{half_life: 600},
    unit: "load",
    tags: ["load", "effort", "capacity"],
    metadata: %{
      theoretical_basis: "cognitive_load_theory",
      components: ["intrinsic", "extraneous", "germane"],
      capacity_threshold: 0.85
    }
  )

  defresonance(:cognitive_load,
    influences: [
      # High load → fatigue (5 min sustained)
      {:mental_fatigue, 0.7, delay: 300},
      # High load → stress (3 min)
      {:stress, 0.5, delay: 180},
      # Load → attention capacity down
      {:attention_capacity, -0.6, delay: 0},
      # Overload → learning down
      {:learning_efficiency, -0.5, delay: 120}
    ]
  )

  # ==========================================================================
  # FLEXIBILITY & REASONING
  # ==========================================================================

  defmodality(:mental_flexibility,
    layer: :l3_cognitive,
    name: "Mental Flexibility",
    description: """
    Ability to shift cognitive sets, adapt strategies, consider alternatives.
    Range: 0.0 (rigid, perseverative) to 1.0 (highly flexible).

    **Neuroscience**: Depends on prefrontal cortex (especially dorsolateral
    and ventrolateral regions). Measured by Wisconsin Card Sorting Test,
    trail making test B, task-switching paradigms.

    **Impaired By**: Stress (cortisol), fatigue, aging, frontal lobe damage,
    autism spectrum (cognitive rigidity), depression (cognitive inflexibility).

    **Decay** (30 min): Flexibility decreases with sustained focus on single
    task (functional fixedness accumulation).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "flexibility",
    tags: ["flexibility", "executive_function", "prefrontal"],
    metadata: %{
      brain_regions: ["dlpfc", "vlpfc", "acc"],
      impaired_by: ["stress", "fatigue", "frontal_damage"],
      measured_by: ["wcst", "tmt_b", "task_switching"]
    }
  )

  defresonance(:mental_flexibility,
    influences: [
      # Flexibility → creativity (1 min)
      {:creativity, 0.6, delay: 60},
      # Flexibility → problem-solving
      {:problem_solving_quality, 0.5, delay: 120},
      # Flexibility → adaptability (3 min)
      {:adaptability, 0.7, delay: 180},
      # Flexibility → rigidity (inverse)
      {:cognitive_rigidity, -0.8, delay: 0}
    ]
  )

  defmodality(:reasoning_depth,
    layer: :l3_cognitive,
    name: "Reasoning Depth",
    description: """
    Depth of analytical reasoning and logical inference.
    Range: 0.0 (shallow heuristics, System 1) to 1.0 (deep analysis, System 2).

    **Dual Process Theory** (Kahneman): System 1 (fast, automatic, intuitive)
    vs System 2 (slow, effortful, analytical). This modality reflects System 2
    engagement.

    **Effort**: Deep reasoning is effortful, depleting (ego depletion theory).
    Requires adequate glucose, low cognitive load, motivation.

    **Decay** (15 min): Without explicit engagement, reasoning defaults to
    shallower, heuristic-based System 1 processing.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 15 minutes
    decay_params: %{half_life: 900},
    unit: "depth",
    tags: ["reasoning", "system2", "analytical"],
    metadata: %{
      theoretical_basis: "dual_process_theory",
      system1_vs_system2: true,
      effort_required: "high",
      glucose_dependent: true
    }
  )

  defresonance(:reasoning_depth,
    influences: [
      # Depth → analytical thinking
      {:analytical_thinking, 0.8, delay: 0},
      # Depth → intuition (trade-off)
      {:intuitive_thinking, -0.5, delay: 0},
      # Deep reasoning → decision quality
      {:decision_quality, 0.6, delay: 120},
      # Deep reasoning → load increase
      {:cognitive_load, 0.5, delay: 0}
    ]
  )

  defmodality(:problem_solving_mode,
    layer: :l3_cognitive,
    name: "Problem Solving Mode",
    description: """
    Current dominant problem-solving approach/strategy.
    Values: analytical, intuitive, creative, systematic.

    **Analytical**: Logical, step-by-step, rule-based (convergent thinking).
    **Intuitive**: Pattern-based, holistic, gut feeling (implicit knowledge).
    **Creative**: Divergent, novel, unconventional (brainstorming).
    **Systematic**: Methodical, exhaustive, procedural (algorithm following).

    **Mode Switching**: Triggered by problem type, time pressure, impasse,
    individual differences (cognitive style).

    **Step Decay** (10 min): Without active engagement, reverts to default
    mode (typically intuitive for most people in low-stakes situations).
    """,
    dtype: :enum,
    domain: %{
      values: ["analytical", "intuitive", "creative", "systematic"],
      default: "intuitive"
    },
    decay: :step,
    # Reverts to default after 10 min
    decay_params: %{threshold: 600},
    unit: "mode",
    tags: ["problem_solving", "strategy", "cognitive_style"],
    metadata: %{
      convergent_modes: ["analytical", "systematic"],
      divergent_modes: ["creative", "intuitive"],
      default_mode: "intuitive"
    }
  )

  defresonance(:problem_solving_mode,
    influences: [
      # Mode → thinking style (immediate)
      {:thinking_style, 0.9, delay: 0},
      # Creative mode → creativity
      {:creativity, 0.6, delay: 60},
      # Analytical/systematic → precision
      {:precision, 0.5, delay: 30}
    ]
  )

  # ==========================================================================
  # METACOGNITION & AWARENESS
  # ==========================================================================

  defmodality(:metacognitive_awareness,
    layer: :l3_cognitive,
    name: "Metacognitive Awareness",
    description: """
    Self-monitoring and awareness of own cognitive processes.
    Range: 0.0 (no self-monitoring) to 1.0 (high metacognitive awareness).

    **Functions**:
    - **Monitoring**: Tracking comprehension, progress, errors
    - **Control**: Strategy selection, resource allocation, error correction

    **Benefits**: Improved learning, better calibration of confidence,
    adaptive strategy use, error detection and correction.

    **Development**: Increases with age/education. Enhanced by training
    (metacognitive prompts, think-alouds, reflection exercises).

    **Decay** (20 min): Self-monitoring decreases when automatic processing
    takes over (skill automatization).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 20 minutes
    decay_params: %{half_life: 1200},
    unit: "awareness",
    tags: ["metacognition", "self_monitoring", "learning"],
    metadata: %{
      components: ["monitoring", "control"],
      benefits: ["learning", "calibration", "adaptation"],
      trainable: true
    }
  )

  defresonance(:metacognitive_awareness,
    influences: [
      # Awareness → self-regulation (1 min)
      {:self_regulation, 0.7, delay: 60},
      # Awareness → learning (2 min)
      {:learning_efficiency, 0.6, delay: 120},
      # Awareness → error detection
      {:error_detection, 0.8, delay: 0},
      # Awareness → calibration (3 min)
      {:confidence_calibration, 0.5, delay: 180}
    ]
  )

  # ==========================================================================
  # PATTERN RECOGNITION & FLUENCY
  # ==========================================================================

  defmodality(:pattern_recognition,
    layer: :l3_cognitive,
    name: "Pattern Recognition Sensitivity",
    description: """
    Ability to detect patterns, regularities, and structure in information.
    Range: 0.0 (pattern-blind) to 1.0 (hypersensitive to patterns).

    **Mechanisms**:
    - **Implicit learning**: Unconscious abstraction of statistical regularities
    - **Chunking**: Grouping elements into meaningful units
    - **Schema activation**: Recognizing familiar configurations

    **Individual Differences**: Higher in experts vs novices (domain-specific),
    enhanced by experience, practice, exposure to exemplars.

    **Decay** (30 min): Pattern sensitivity decreases without continued
    exposure to structured information.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "sensitivity",
    tags: ["pattern_recognition", "implicit_learning", "expertise"],
    metadata: %{
      mechanisms: ["implicit_learning", "chunking", "schema_activation"],
      expertise_dependent: true,
      development: "experience_driven"
    }
  )

  defresonance(:pattern_recognition,
    influences: [
      # Pattern recognition → intuition
      {:intuition, 0.7, delay: 60},
      # Pattern recognition → insight
      {:insight_readiness, 0.6, delay: 120},
      # Pattern recognition → learning speed
      {:learning_speed, 0.5, delay: 180},
      # Pattern recognition → expertise
      {:expertise_expression, 0.6, delay: 0}
    ]
  )

  defmodality(:conceptual_fluency,
    layer: :l3_cognitive,
    name: "Conceptual Fluency",
    description: """
    Ease and speed of accessing and manipulating concepts/ideas.
    Range: 0.0 (conceptually sluggish) to 1.0 (highly fluent).

    **Components**:
    - **Semantic fluency**: Accessing category members (animals, tools)
    - **Verbal fluency**: Generating words (F-A-S test)
    - **Ideational fluency**: Producing ideas (divergent thinking)

    **Neuroscience**: Depends on left temporal and frontal regions,
    semantic networks, executive control.

    **Decay** (30 min): Fluency decreases with fatigue, sustained effort,
    semantic satiation (temporary loss of word meaning with repetition).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "fluency",
    tags: ["fluency", "semantic", "ideation"],
    metadata: %{
      brain_regions: ["left_temporal", "left_frontal"],
      measured_by: ["semantic_fluency", "verbal_fluency", "ideational_fluency"],
      impaired_by: ["fatigue", "semantic_satiation"]
    }
  )

  defresonance(:conceptual_fluency,
    influences: [
      # Fluency → idea generation
      {:idea_generation_rate, 0.8, delay: 0},
      # Fluency → communication
      {:communication_quality, 0.6, delay: 60},
      # Fluency → creativity (2 min)
      {:creativity, 0.5, delay: 120},
      # Fluency → verbal expression
      {:verbal_expression, 0.7, delay: 0}
    ]
  )

  defmodality(:insight_readiness,
    layer: :l3_cognitive,
    name: "Insight Readiness",
    description: """
    Likelihood of sudden insight ("aha!" moments) vs incremental problem-solving.
    Range: 0.0 (analytical grinding) to 1.0 (high insight probability).

    **Insight Characteristics**:
    - Sudden restructuring of problem representation
    - Often preceded by impasse (feeling stuck)
    - Enhanced by incubation (break from problem)
    - Accompanied by positive affect, confidence boost

    **Facilitators**: Positive mood, diffuse attention, relaxation,
    alpha-band EEG activity (8-12 Hz), right hemisphere activation.

    **Inhibitors**: Stress, fixation, narrow focus, time pressure.

    **Very Fast Decay** (5 min): Insight windows are brief, requiring
    timely capture. Moment of insight passes quickly.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 5 minutes (very fast)
    decay_params: %{half_life: 300},
    unit: "readiness",
    tags: ["insight", "aha_moment", "restructuring"],
    metadata: %{
      characteristics: ["sudden", "restructuring", "positive_affect"],
      facilitators: ["positive_mood", "incubation", "relaxation"],
      inhibitors: ["stress", "fixation", "time_pressure"],
      eeg_correlates: ["alpha_burst", "right_hemisphere"]
    }
  )

  defresonance(:insight_readiness,
    influences: [
      # Readiness → aha! (immediate)
      {:aha_moment_probability, 0.9, delay: 0},
      # Readiness → breakthrough
      {:creative_breakthrough, 0.7, delay: 30},
      # Readiness → restructuring
      {:problem_restructuring, 0.6, delay: 60},
      # Insight → joy (5s)
      {:joy, 0.4, delay: 5}
    ]
  )

  # ==========================================================================
  # DYSREGULATION STATES
  # ==========================================================================

  defmodality(:rumination,
    layer: :l3_cognitive,
    name: "Rumination",
    description: """
    Repetitive, negative, self-focused thinking without problem-solving.
    Range: 0.0 (no rumination) to 1.0 (severe perseveration).

    **Types**:
    - **Brooding**: Passive dwelling on problems, "why me?"
    - **Reflection**: Active problem-solving (less maladaptive)

    **Consequences**: Depression, anxiety, impaired problem-solving,
    reduced cognitive flexibility, sustained negative affect.

    **Slow Decay** (40 min): Rumination is self-sustaining (feeds itself).
    Requires deliberate interruption (distraction, mindfulness, cognitive
    restructuring) for faster reduction.

    **Clinical Relevance**: Transdiagnostic symptom (depression, anxiety,
    OCD, PTSD). Target for CBT, MBCT interventions.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.2},
    decay: :exponential,
    # 40 minutes (slow, self-sustaining)
    decay_params: %{half_life: 2400},
    unit: "intensity",
    tags: ["rumination", "perseveration", "negative_thinking"],
    metadata: %{
      types: ["brooding", "reflection"],
      consequences: ["depression", "anxiety", "cognitive_impairment"],
      transdiagnostic: true,
      interventions: ["cbt", "mbct", "distraction", "mindfulness"]
    }
  )

  defresonance(:rumination,
    influences: [
      # Rumination → sadness (2 min)
      {:sadness, 0.6, delay: 120},
      # Rumination → anxiety (3 min)
      {:anxiety, 0.5, delay: 180},
      # Rumination → flexibility down
      {:cognitive_flexibility, -0.7, delay: 60},
      # Rumination → problem-solving down
      {:problem_solving_quality, -0.6, delay: 120},
      # Rumination → present focus down
      {:present_focus, -0.5, delay: 0}
    ]
  )

  defmodality(:mental_clarity,
    layer: :l3_cognitive,
    name: "Mental Clarity vs Fog",
    description: """
    Subjective experience of clear vs foggy/cloudy thinking.
    Range: 0.0 (severe brain fog) to 1.0 (crystal clarity).

    **Overlap with cognitive_clarity**: This is the subjective/phenomenological
    aspect, while cognitive_clarity is more objective/performance-based.

    **Brain Fog Causes**: Sleep deprivation, dehydration, chronic stress,
    inflammation, hormonal changes, medications, neurological conditions.

    **Linear Decay** (slower: 0.06/hour = ~16 hours): Reflects adenosine
    accumulation and homeostatic sleep drive. Slower than cognitive_clarity
    to model subjective vs objective divergence.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :linear,
    # 6% per hour (~16 hours to zero)
    decay_params: %{rate: 0.06},
    unit: "subjective_clarity",
    tags: ["clarity", "brain_fog", "subjective"],
    metadata: %{
      distinction: "subjective_vs_objective",
      causes_of_fog: ["sleep_debt", "dehydration", "stress", "inflammation"],
      related_to: "cognitive_clarity"
    }
  )

  defresonance(:mental_clarity,
    influences: [
      # Clarity → fog (inverse)
      {:cognitive_fog, -0.9, delay: 0},
      # Clarity → confidence
      {:decision_confidence, 0.5, delay: 60},
      # Clarity → energy (2 min)
      {:mental_energy, 0.4, delay: 120},
      # Clarity → confusion (inverse)
      {:confusion, -0.7, delay: 0}
    ]
  )

  defmodality(:abstraction_level,
    layer: :l3_cognitive,
    name: "Abstraction Level",
    description: """
    Level of cognitive abstraction: concrete (low-level, detailed) vs
    abstract (high-level, conceptual).
    Range: 0.0 (concrete, detail-focused) to 1.0 (abstract, big-picture).

    **Construal Level Theory** (Trope & Liberman): Psychological distance
    (temporal, spatial, social, hypothetical) promotes abstract construal.

    **Functions**:
    - **High abstraction**: Strategic thinking, pattern recognition, analogies
    - **Low abstraction**: Detail attention, implementation, execution

    **Context-Dependent**: Shifts based on task demands (planning → abstract,
    execution → concrete), time horizon (distant future → abstract).

    **Decay** (20 min): Without explicit maintenance, defaults toward
    moderate/concrete level (closer to immediate experience).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 20 minutes
    decay_params: %{half_life: 1200},
    unit: "abstraction",
    tags: ["abstraction", "construal_level", "big_picture"],
    metadata: %{
      theoretical_basis: "construal_level_theory",
      high_functions: ["strategy", "patterns", "analogies"],
      low_functions: ["details", "implementation", "execution"],
      context_dependent: true
    }
  )

  defresonance(:abstraction_level,
    influences: [
      # Abstract → big picture
      {:big_picture_thinking, 0.8, delay: 0},
      # Abstract → detail (trade-off)
      {:detail_orientation, -0.6, delay: 0},
      # Abstract → strategic (1 min)
      {:strategic_thinking, 0.7, delay: 60},
      # Abstract → systems (2 min)
      {:systems_thinking, 0.6, delay: 120}
    ]
  )
end
