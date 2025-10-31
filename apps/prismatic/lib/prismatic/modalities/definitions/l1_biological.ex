defmodule Prismatic.Modalities.Definitions.L1Biological do
  @moduledoc """
  Layer 1: Biological Modalities (10 modalities)

  Physiological states and biological processes that form the foundation
  of agent state. These modalities represent measurable physical states
  that influence higher-level cognitive and emotional processes.

  ## Categories

  - **Cardiovascular**: Heart rate variability, autonomic balance
  - **Respiratory**: Breathing rate, respiratory coherence
  - **Endocrine**: Cortisol level, blood glucose
  - **Sleep/Energy**: Sleep quality, physical energy, hydration
  - **Neuromuscular**: Muscle tension

  ## Typical Decay

  Most biological modalities use exponential decay with half-lives ranging
  from 3 minutes (breathing rate) to 2 hours (cortisol). This reflects
  the natural homeostatic regulation of physiological systems.

  ## Resonance Patterns

  Biological modalities primarily influence:
  - L2 Affective (stress, anxiety, calmness)
  - L3 Cognitive (clarity, performance, fatigue)
  - Other L1 Biological (cascading effects)
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # CARDIOVASCULAR MODALITIES
  # ==========================================================================

  defmodality(:heart_rate_variability,
    layer: :l1_biological,
    name: "Heart Rate Variability",
    description: """
    Variation in time interval between heartbeats (RMSSD in milliseconds).
    Higher HRV indicates better autonomic nervous system regulation and stress resilience.
    Strong inverse relationship with stress and anxiety.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 200.0, step: 1.0, default: 60.0},
    decay: :exponential,
    # 5 minutes
    decay_params: %{half_life: 300},
    unit: "ms",
    tags: ["cardiovascular", "stress_marker", "autonomic"],
    metadata: %{
      category: "cardiovascular",
      clinical_significance: "high",
      monitoring_frequency: "continuous"
    }
  )

  defresonance(:heart_rate_variability,
    influences: [
      # HRV up → stress down (immediate inverse)
      {:stress, -0.65, delay: 0},
      # HRV up → anxiety down
      {:anxiety, -0.55, delay: 0},
      # HRV up → calmness up (30s delay)
      {:calmness, 0.6, delay: 30},
      # HRV up → parasympathetic shift
      {:autonomic_balance, 0.7, delay: 0},
      # HRV up → clarity up (1 min delay)
      {:cognitive_clarity, 0.35, delay: 60}
    ]
  )

  defmodality(:autonomic_balance,
    layer: :l1_biological,
    name: "Autonomic Balance",
    description: """
    Balance between sympathetic (fight/flight) and parasympathetic (rest/digest)
    nervous system activity. Scale: -1.0 (sympathetic dominant) to +1.0 (parasympathetic dominant).
    Zero represents balanced autonomic tone.
    """,
    dtype: :scalar,
    domain: %{min: -1.0, max: 1.0, step: 0.05, default: 0.0},
    decay: :exponential,
    # 5 minutes, returns toward neutral
    decay_params: %{half_life: 300},
    unit: "normalized",
    tags: ["autonomic", "stress_regulation", "cardiovascular"],
    metadata: %{
      category: "autonomic",
      interpretation: %{
        negative: "sympathetic_dominant",
        neutral: "balanced",
        positive: "parasympathetic_dominant"
      }
    }
  )

  defresonance(:autonomic_balance,
    influences: [
      # Parasympathetic → stress down
      {:stress, -0.7, delay: 0},
      # Parasympathetic → relaxation up
      {:relaxation, 0.6, delay: 30},
      # Parasympathetic → HRV up
      {:heart_rate_variability, 0.5, delay: 0},
      # Parasympathetic → breathing slower
      {:breathing_rate, -0.4, delay: 30}
    ]
  )

  # ==========================================================================
  # RESPIRATORY MODALITIES
  # ==========================================================================

  defmodality(:breathing_rate,
    layer: :l1_biological,
    name: "Breathing Rate",
    description: """
    Respiratory rate in breaths per minute. Normal resting range: 12-20 bpm.
    Elevated rate indicates stress, anxiety, or physical exertion.
    Reduced rate indicates relaxation or focused breathing practice.
    """,
    dtype: :scalar,
    domain: %{min: 8.0, max: 40.0, step: 0.5, default: 15.0},
    decay: :exponential,
    # 3 minutes, returns to baseline
    decay_params: %{half_life: 180},
    unit: "breaths/min",
    tags: ["respiratory", "stress_marker", "autonomic"],
    metadata: %{
      category: "respiratory",
      normal_range: %{min: 12.0, max: 20.0},
      stress_threshold: 25.0
    }
  )

  defresonance(:breathing_rate,
    influences: [
      # Fast breathing → anxiety up
      {:anxiety, 0.5, delay: 0},
      # Fast breathing → stress up
      {:stress, 0.45, delay: 0},
      # Fast breathing → relaxation down
      {:relaxation, -0.6, delay: 60},
      # Fast breathing → sympathetic shift
      {:autonomic_balance, -0.4, delay: 30}
    ]
  )

  # ==========================================================================
  # ENDOCRINE MODALITIES
  # ==========================================================================

  defmodality(:cortisol_level,
    layer: :l1_biological,
    name: "Cortisol Level",
    description: """
    Primary stress hormone level (normalized 0.0-1.0 scale).
    Follows circadian rhythm (high morning, low evening) and spikes with stress.
    Chronic elevation indicates sustained stress and burnout risk.
    Slow decay (2-hour half-life) reflects actual cortisol metabolism.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.01, default: 0.3},
    decay: :exponential,
    # 2 hours (realistic cortisol metabolism)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["endocrine", "stress_hormone", "circadian"],
    metadata: %{
      category: "endocrine",
      circadian_variation: true,
      peak_time: "morning",
      clinical_significance: "high"
    }
  )

  defresonance(:cortisol_level,
    influences: [
      # Cortisol up → stress up (5 min delay)
      {:stress, 0.8, delay: 300},
      # Chronic cortisol → fatigue (30 min)
      {:fatigue, 0.6, delay: 1800},
      # Cortisol up → immunity down (1 hour)
      {:immune_resilience, -0.5, delay: 3600},
      # Cortisol up → performance down (15 min)
      {:cognitive_performance, -0.3, delay: 900}
    ]
  )

  defmodality(:blood_glucose,
    layer: :l1_biological,
    name: "Blood Glucose Level",
    description: """
    Blood sugar level (normalized from 70-180 mg/dL range).
    Affects energy, cognitive performance, and mood stability.
    Decays with 90-minute half-life (realistic glucose metabolism).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.01, default: 0.5},
    decay: :exponential,
    # 90 minutes
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["metabolic", "energy", "cognitive_fuel"],
    metadata: %{
      category: "metabolic",
      normal_range_mg_dl: %{min: 70, max: 100},
      optimal_normalized: 0.4
    }
  )

  defresonance(:blood_glucose,
    influences: [
      # Glucose up → energy up (5 min)
      {:physical_energy, 0.7, delay: 300},
      # Glucose up → cognition up (10 min)
      {:cognitive_performance, 0.5, delay: 600},
      # Glucose up → clarity up (5 min)
      {:mental_clarity, 0.4, delay: 300},
      # Stable glucose → irritability down
      {:irritability, -0.3, delay: 900}
    ]
  )

  # ==========================================================================
  # SLEEP & ENERGY MODALITIES
  # ==========================================================================

  defmodality(:sleep_quality,
    layer: :l1_biological,
    name: "Sleep Quality",
    description: """
    Subjective and objective sleep quality (0.0 = terrible, 1.0 = excellent).
    Incorporates sleep duration, depth, continuity, and restorativeness.
    Linear decay (0.05/hour) reflects gradual degradation of sleep benefit.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :linear,
    # Degrades 5% per hour since waking
    decay_params: %{rate: 0.05},
    unit: "normalized",
    tags: ["sleep", "recovery", "circadian"],
    metadata: %{
      category: "sleep",
      measurement_time: "upon_waking",
      factors: ["duration", "depth", "continuity", "restorativeness"]
    }
  )

  defresonance(:sleep_quality,
    influences: [
      # Good sleep → clarity up (immediate)
      {:cognitive_clarity, 0.6, delay: 0},
      # Good sleep → energy up
      {:physical_energy, 0.7, delay: 0},
      # Good sleep → resilience up
      {:mental_resilience, 0.5, delay: 0},
      # Good sleep → irritability down
      {:irritability, -0.5, delay: 0},
      # Good sleep → learning up
      {:learning_capacity, 0.4, delay: 0}
    ]
  )

  defmodality(:physical_energy,
    layer: :l1_biological,
    name: "Physical Energy Level",
    description: """
    Subjective physical energy and vitality (0.0 = exhausted, 1.0 = highly energized).
    Influenced by sleep, nutrition, exercise, and circadian rhythm.
    Linear decay (0.1/hour) reflects energy expenditure during waking hours.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :linear,
    # Degrades 10% per hour during activity
    decay_params: %{rate: 0.1},
    unit: "normalized",
    tags: ["energy", "vitality", "performance"],
    metadata: %{
      category: "energy",
      influenced_by: ["sleep", "nutrition", "exercise", "circadian_rhythm"]
    }
  )

  defresonance(:physical_energy,
    influences: [
      # Energy up → motivation up
      {:motivation, 0.6, delay: 0},
      # Energy up → performance up
      {:task_performance, 0.5, delay: 0},
      # Energy up → stamina up
      {:mental_stamina, 0.45, delay: 0},
      # Energy up → fatigue down
      {:fatigue, -0.7, delay: 0}
    ]
  )

  defmodality(:hydration_level,
    layer: :l1_biological,
    name: "Hydration Level",
    description: """
    Body hydration status (0.0 = severely dehydrated, 1.0 = optimally hydrated).
    Affects cognitive performance, physical performance, and mood.
    Linear decay (0.05/hour) reflects water loss through normal metabolism.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.8},
    decay: :linear,
    # Degrades 5% per hour
    decay_params: %{rate: 0.05},
    unit: "normalized",
    tags: ["hydration", "metabolic", "performance"],
    metadata: %{
      category: "hydration",
      optimal_range: %{min: 0.7, max: 1.0},
      dehydration_threshold: 0.5
    }
  )

  defresonance(:hydration_level,
    influences: [
      # Hydration up → clarity up (5 min)
      {:cognitive_clarity, 0.4, delay: 300},
      # Hydration up → performance up (10 min)
      {:physical_performance, 0.5, delay: 600},
      # Hydration up → headache down (15 min)
      {:headache, -0.6, delay: 900},
      # Hydration up → fatigue down
      {:mental_fatigue, -0.35, delay: 300}
    ]
  )

  # ==========================================================================
  # NEUROMUSCULAR MODALITIES
  # ==========================================================================

  defmodality(:muscle_tension,
    layer: :l1_biological,
    name: "Muscle Tension",
    description: """
    Overall skeletal muscle tension (0.0 = fully relaxed, 1.0 = severe tension).
    Often correlates with stress, anxiety, and poor posture.
    Exponential decay (10-minute half-life) as muscles gradually relax.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 10 minutes
    decay_params: %{half_life: 600},
    unit: "normalized",
    tags: ["neuromuscular", "stress_marker", "tension"],
    metadata: %{
      category: "neuromuscular",
      common_areas: ["neck", "shoulders", "jaw", "back"],
      stress_indicator: true
    }
  )

  defresonance(:muscle_tension,
    influences: [
      # Tension up → stress up (immediate)
      {:stress, 0.6, delay: 0},
      # Tension up → discomfort up
      {:discomfort, 0.7, delay: 0},
      # Tension up → relaxation down
      {:relaxation, -0.55, delay: 0},
      # Tension up → comfort down
      {:physical_comfort, -0.5, delay: 0}
    ]
  )

  defmodality(:circadian_alignment,
    layer: :l1_biological,
    name: "Circadian Alignment",
    description: """
    Alignment with natural circadian rhythm (0.0 = severely misaligned, 1.0 = perfectly aligned).
    Follows sinusoidal pattern over 24 hours. No decay (follows circadian function).
    Influences alertness, sleep quality, and metabolic function.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.01, default: 0.8},
    # Follows circadian rhythm function, not simple decay
    decay: :none,
    decay_params: %{},
    unit: "normalized",
    tags: ["circadian", "rhythm", "sleep_wake"],
    metadata: %{
      category: "circadian",
      period: "24_hours",
      computation: "sinusoidal_function",
      influenced_by: ["light_exposure", "sleep_schedule", "meal_timing"]
    }
  )

  defresonance(:circadian_alignment,
    influences: [
      # Aligned → alertness up (during day)
      {:alertness, 0.7, delay: 0},
      # Aligned → better sleep (at night)
      {:sleep_quality, 0.6, delay: 0},
      # Aligned → metabolism optimized
      {:metabolic_efficiency, 0.5, delay: 0},
      # Aligned → proper cortisol rhythm
      {:cortisol_level, 0.4, delay: 0}
    ]
  )
end
