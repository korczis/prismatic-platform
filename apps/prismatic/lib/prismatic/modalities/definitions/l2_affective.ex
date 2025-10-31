defmodule Prismatic.Modalities.Definitions.L2Affective do
  @moduledoc """
  Layer 2: Affective Modalities (15 modalities)

  Emotional states based on the circumplex model of affect extended with
  social emotions. These modalities represent current emotional states that
  influence cognition, motivation, and behavior.

  ## Emotional Framework

  Based on:
  - **Plutchik's Wheel of Emotions** (8 primary emotions)
  - **Circumplex Model** (valence × arousal dimensions)
  - **Social Emotions** (trust, gratitude, shame, pride)

  ## Primary Emotions (8)
  - Joy, Sadness, Fear, Anger, Surprise, Disgust, Trust, Anticipation

  ## Extended Emotions (7)
  - Contentment, Anxiety, Excitement, Frustration, Gratitude, Shame, Pride

  ## Decay Characteristics

  - **Fast Decay** (< 5 min): Surprise (1 min)
  - **Medium Decay** (15-30 min): Fear, Anger, Excitement
  - **Slow Decay** (30-60 min): Joy, Sadness, Anxiety
  - **Very Slow** (> 1 hour): Trust, Contentment

  ## Resonance Patterns

  Affective modalities influence:
  - L1 Biological (cortisol, HRV, muscle tension)
  - L3 Cognitive (attention, memory, reasoning)
  - L4 Social (rapport, empathy, communication)
  - Other L2 Affective (emotion cascades)
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # PRIMARY EMOTIONS (Plutchik's 8)
  # ==========================================================================

  defmodality(:joy,
    layer: :l2_affective,
    name: "Joy",
    description: """
    Positive emotion characterized by happiness, pleasure, and well-being.
    High valence, moderate to high arousal. Broadens cognitive scope and
    promotes approach behavior. Decays over 30 minutes.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "intensity",
    tags: ["positive", "high_valence", "primary_emotion"],
    metadata: %{
      valence: "positive",
      arousal: "moderate_to_high",
      circumplex_position: %{valence: 0.8, arousal: 0.6}
    }
  )

  defresonance(:joy,
    influences: [
      # Joy → contentment (1 min)
      {:contentment, 0.6, delay: 60},
      # Joy → enthusiasm (30s)
      {:enthusiasm, 0.7, delay: 30},
      # Joy → optimism
      {:optimism, 0.5, delay: 60},
      # Joy suppresses sadness
      {:sadness, -0.7, delay: 0},
      # Joy reduces anxiety
      {:anxiety, -0.4, delay: 30},
      # Joy → cognitive flexibility
      {:cognitive_flexibility, 0.4, delay: 60}
    ]
  )

  defmodality(:sadness,
    layer: :l2_affective,
    name: "Sadness",
    description: """
    Negative emotion characterized by sorrow, grief, and low energy.
    Low valence, low arousal. Narrows cognitive focus and promotes
    withdrawal. Slow decay (1 hour half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.2},
    decay: :exponential,
    # 1 hour
    decay_params: %{half_life: 3600},
    unit: "intensity",
    tags: ["negative", "low_valence", "primary_emotion"],
    metadata: %{
      valence: "negative",
      arousal: "low",
      circumplex_position: %{valence: -0.7, arousal: -0.5}
    }
  )

  defresonance(:sadness,
    influences: [
      # Sadness suppresses joy
      {:joy, -0.8, delay: 0},
      # Sadness → motivation down (2 min)
      {:motivation, -0.6, delay: 120},
      # Sadness → withdrawal (5 min)
      {:social_withdrawal, 0.5, delay: 300},
      # Sadness → rumination (3 min)
      {:rumination, 0.6, delay: 180},
      # Sadness → energy down
      {:physical_energy, -0.4, delay: 300}
    ]
  )

  defmodality(:fear,
    layer: :l2_affective,
    name: "Fear",
    description: """
    Negative emotion in response to perceived threat or danger.
    Low valence, high arousal. Heightens vigilance and prepares for
    avoidance/escape. Medium decay (15 min half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.1},
    decay: :exponential,
    # 15 minutes
    decay_params: %{half_life: 900},
    unit: "intensity",
    tags: ["negative", "high_arousal", "primary_emotion", "threat_response"],
    metadata: %{
      valence: "negative",
      arousal: "high",
      circumplex_position: %{valence: -0.8, arousal: 0.7},
      function: "threat_detection_and_avoidance"
    }
  )

  defresonance(:fear,
    influences: [
      # Fear → anxiety (30s)
      {:anxiety, 0.7, delay: 30},
      # Fear → vigilance (immediate)
      {:vigilance, 0.8, delay: 0},
      # Fear → HRV down
      {:heart_rate_variability, -0.6, delay: 0},
      # Fear → cortisol up (5 min)
      {:cortisol_level, 0.5, delay: 300},
      # Fear → narrow attention
      {:attention_narrowing, 0.7, delay: 0},
      # Fear → trust down
      {:trust, -0.5, delay: 60}
    ]
  )

  defmodality(:anger,
    layer: :l2_affective,
    name: "Anger",
    description: """
    Negative emotion in response to perceived injustice or obstacle.
    Low valence, high arousal. Energizes and prepares for confrontation.
    Medium decay (20 min half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.1},
    decay: :exponential,
    # 20 minutes
    decay_params: %{half_life: 1200},
    unit: "intensity",
    tags: ["negative", "high_arousal", "primary_emotion", "approach_motivation"],
    metadata: %{
      valence: "negative",
      arousal: "high",
      circumplex_position: %{valence: -0.6, arousal: 0.8},
      function: "obstacle_removal"
    }
  )

  defresonance(:anger,
    influences: [
      # Anger ↔ frustration overlap
      {:frustration, 0.7, delay: 0},
      # Anger → aggression (1 min)
      {:aggression_tendency, 0.6, delay: 60},
      # Anger → patience down
      {:patience, -0.7, delay: 0},
      # Anger → empathy down
      {:empathy_resonance, -0.5, delay: 30},
      # Anger → muscle tension
      {:muscle_tension, 0.5, delay: 0},
      # Anger → impulse control down
      {:impulse_control, -0.4, delay: 30}
    ]
  )

  defmodality(:surprise,
    layer: :l2_affective,
    name: "Surprise",
    description: """
    Neutral to positive emotion in response to unexpected events.
    Variable valence, high arousal. Brief duration with very fast decay
    (1 minute half-life). Triggers orientation response.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.0},
    decay: :exponential,
    # 1 minute (very fast)
    decay_params: %{half_life: 60},
    unit: "intensity",
    tags: ["neutral", "high_arousal", "primary_emotion", "brief"],
    metadata: %{
      valence: "neutral_to_positive",
      arousal: "very_high",
      duration: "brief",
      function: "orientation_and_appraisal"
    }
  )

  defresonance(:surprise,
    influences: [
      # Surprise → curiosity (5s)
      {:curiosity, 0.8, delay: 5},
      # Surprise → alertness (immediate)
      {:alertness, 0.7, delay: 0},
      # Surprise → focused attention
      {:attention_focus, 0.6, delay: 0},
      # Surprise disrupts anticipation
      {:anticipation, -0.5, delay: 30}
    ]
  )

  defmodality(:disgust,
    layer: :l2_affective,
    name: "Disgust",
    description: """
    Negative emotion in response to aversive stimuli (contamination, violation).
    Low valence, low to moderate arousal. Promotes avoidance and rejection.
    Medium decay (15 min half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.0},
    decay: :exponential,
    # 15 minutes
    decay_params: %{half_life: 900},
    unit: "intensity",
    tags: ["negative", "low_arousal", "primary_emotion", "avoidance"],
    metadata: %{
      valence: "negative",
      arousal: "low_to_moderate",
      function: "contamination_avoidance"
    }
  )

  defresonance(:disgust,
    influences: [
      # Disgust → avoidance (immediate)
      {:avoidance_tendency, 0.8, delay: 0},
      # Disgust → rejection
      {:rejection, 0.7, delay: 30},
      # Disgust → nausea (physical)
      {:nausea, 0.5, delay: 60},
      # Disgust → openness down
      {:openness, -0.6, delay: 60}
    ]
  )

  defmodality(:trust,
    layer: :l2_affective,
    name: "Trust",
    description: """
    Positive social emotion involving confidence in others' reliability.
    High valence, low arousal. Foundation for cooperation and bonding.
    Very slow decay (1 hour), reflects stability of trust.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :linear,
    # Very slow: 1% per hour
    decay_params: %{rate: 0.01},
    unit: "intensity",
    tags: ["positive", "social", "primary_emotion", "stable"],
    metadata: %{
      valence: "positive",
      arousal: "low",
      stability: "high",
      domain: "social"
    }
  )

  defresonance(:trust,
    influences: [
      # Trust → rapport (1 min)
      {:rapport, 0.7, delay: 60},
      # Trust → openness (2 min)
      {:openness, 0.6, delay: 120},
      # Trust → vulnerability tolerance
      {:vulnerability_tolerance, 0.5, delay: 180},
      # Trust → fear down
      {:fear, -0.6, delay: 60},
      # Trust → defensiveness down
      {:defensiveness, -0.5, delay: 120}
    ]
  )

  defmodality(:anticipation,
    layer: :l2_affective,
    name: "Anticipation",
    description: """
    Positive emotion of looking forward to future events.
    Moderate valence, moderate arousal. Prepares for upcoming actions.
    Medium decay (10 min half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 10 minutes
    decay_params: %{half_life: 600},
    unit: "intensity",
    tags: ["positive", "moderate_arousal", "primary_emotion", "future_oriented"],
    metadata: %{
      valence: "positive",
      arousal: "moderate",
      temporal_focus: "future"
    }
  )

  defresonance(:anticipation,
    influences: [
      # Anticipation → excitement
      {:excitement, 0.6, delay: 30},
      # Anticipation → preparedness
      {:preparedness, 0.7, delay: 60},
      # Anticipation → planning
      {:planning_mode, 0.5, delay: 120},
      # Anticipation → present focus down
      {:present_focus, -0.4, delay: 60}
    ]
  )

  # ==========================================================================
  # EXTENDED EMOTIONS (7 Additional)
  # ==========================================================================

  defmodality(:contentment,
    layer: :l2_affective,
    name: "Contentment",
    description: """
    Positive emotion of satisfaction and peace. Low arousal, high valence.
    Promotes rest and appreciation. Slow decay (40 min half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 40 minutes
    decay_params: %{half_life: 2400},
    unit: "intensity",
    tags: ["positive", "low_arousal", "satisfaction"],
    metadata: %{
      valence: "positive",
      arousal: "low",
      circumplex_position: %{valence: 0.7, arousal: -0.3}
    }
  )

  defresonance(:contentment,
    influences: [
      # Contentment → gratitude
      {:gratitude, 0.5, delay: 120},
      # Contentment → satisfaction
      {:satisfaction, 0.7, delay: 60},
      # Contentment → striving down
      {:striving, -0.5, delay: 180},
      # Contentment → restfulness
      {:restfulness, 0.6, delay: 120}
    ]
  )

  defmodality(:anxiety,
    layer: :l2_affective,
    name: "Anxiety",
    description: """
    Negative emotion of apprehension about uncertain future threats.
    Low valence, moderate to high arousal. Sustained fear without clear object.
    Slow decay (20 min half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.2},
    decay: :exponential,
    # 20 minutes
    decay_params: %{half_life: 1200},
    unit: "intensity",
    tags: ["negative", "high_arousal", "worry", "threat_anticipation"],
    metadata: %{
      valence: "negative",
      arousal: "moderate_to_high",
      temporal_focus: "future",
      object: "uncertain_threat"
    }
  )

  defresonance(:anxiety,
    influences: [
      # Anxiety → worry (1 min)
      {:worry, 0.8, delay: 60},
      # Anxiety ↔ stress overlap
      {:stress, 0.7, delay: 0},
      # Anxiety → cortisol (5 min)
      {:cortisol_level, 0.6, delay: 300},
      # Anxiety → HRV down
      {:heart_rate_variability, -0.5, delay: 0},
      # Anxiety → breathing rate up
      {:breathing_rate, 0.4, delay: 0},
      # Anxiety → clarity down (2 min)
      {:cognitive_clarity, -0.5, delay: 120},
      # Anxiety → sleep quality down
      {:sleep_quality, -0.4, delay: 0}
    ]
  )

  defmodality(:excitement,
    layer: :l2_affective,
    name: "Excitement",
    description: """
    Positive emotion of energized enthusiasm. High valence, high arousal.
    Promotes approach and engagement. Medium decay (15 min half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 15 minutes
    decay_params: %{half_life: 900},
    unit: "intensity",
    tags: ["positive", "high_arousal", "enthusiasm", "approach"],
    metadata: %{
      valence: "positive",
      arousal: "high",
      circumplex_position: %{valence: 0.8, arousal: 0.8}
    }
  )

  defresonance(:excitement,
    influences: [
      # Excitement ↔ enthusiasm overlap
      {:enthusiasm, 0.8, delay: 0},
      # Excitement → energy (1 min)
      {:energy_level, 0.6, delay: 60},
      # Excitement → motivation
      {:motivation, 0.7, delay: 30},
      # Excitement → focus down (scattered)
      {:focus, -0.3, delay: 60},
      # Excitement → impulse control down
      {:impulse_control, -0.4, delay: 30}
    ]
  )

  defmodality(:frustration,
    layer: :l2_affective,
    name: "Frustration",
    description: """
    Negative emotion from blocked goals or repeated failures.
    Low valence, moderate arousal. Precursor to anger. Medium decay (30 min).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.2},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "intensity",
    tags: ["negative", "moderate_arousal", "goal_blocking"],
    metadata: %{
      valence: "negative",
      arousal: "moderate",
      cause: "goal_obstruction"
    }
  )

  defresonance(:frustration,
    influences: [
      # Frustration → anger (3 min buildup)
      {:anger, 0.6, delay: 180},
      # Frustration → impatience (1 min)
      {:impatience, 0.7, delay: 60},
      # Frustration → persistence down (5 min)
      {:persistence, -0.5, delay: 300},
      # Frustration → problem solving down
      {:problem_solving_quality, -0.4, delay: 120}
    ]
  )

  defmodality(:gratitude,
    layer: :l2_affective,
    name: "Gratitude",
    description: """
    Positive social emotion of appreciation for benefits received.
    High valence, low arousal. Strengthens social bonds. Slow decay (1 hour).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 1 hour
    decay_params: %{half_life: 3600},
    unit: "intensity",
    tags: ["positive", "social", "appreciation", "prosocial"],
    metadata: %{
      valence: "positive",
      arousal: "low",
      domain: "social",
      function: "relationship_strengthening"
    }
  )

  defresonance(:gratitude,
    influences: [
      # Gratitude → contentment (2 min)
      {:contentment, 0.6, delay: 120},
      # Gratitude → social connection (3 min)
      {:connection, 0.7, delay: 180},
      # Gratitude → generosity (5 min)
      {:generosity, 0.5, delay: 300},
      # Gratitude → well-being (4 min)
      {:well_being, 0.5, delay: 240}
    ]
  )

  defmodality(:shame,
    layer: :l2_affective,
    name: "Shame",
    description: """
    Negative self-conscious emotion from perceived deficiency or failure.
    Very low valence, moderate arousal. Promotes withdrawal and hiding.
    Slow decay (40 min half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.0},
    decay: :exponential,
    # 40 minutes
    decay_params: %{half_life: 2400},
    unit: "intensity",
    tags: ["negative", "self_conscious", "social", "withdrawal"],
    metadata: %{
      valence: "very_negative",
      arousal: "moderate",
      self_focus: "negative",
      social_function: "status_regulation"
    },
    influences: [
      # Shame → self-esteem down (1 min)
      {:self_esteem, -0.7, delay: 60},
      # Shame → withdrawal (2 min)
      {:social_withdrawal, 0.6, delay: 120},
      # Shame → defensiveness (3 min)
      {:defensiveness, 0.5, delay: 180},
      # Shame → vulnerability up
      {:vulnerability, 0.4, delay: 60},
      # Shame → eye contact down (immediate)
      {:eye_contact, -0.6, delay: 0}
    ]
  )

  defmodality(:pride,
    layer: :l2_affective,
    name: "Pride",
    description: """
    Positive self-conscious emotion from achievement or competence.
    High valence, moderate arousal. Boosts confidence and motivation.
    Medium decay (30 min half-life).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "intensity",
    tags: ["positive", "self_conscious", "achievement"],
    metadata: %{
      valence: "positive",
      arousal: "moderate",
      self_focus: "positive",
      function: "competence_signaling"
    }
  )

  defresonance(:pride,
    influences: [
      # Pride → self-esteem up (1 min)
      {:self_esteem, 0.7, delay: 60},
      # Pride → confidence (2 min)
      {:confidence, 0.6, delay: 120},
      # Pride → motivation (3 min)
      {:motivation, 0.5, delay: 180},
      # Pride → humility down (5 min, if excessive)
      {:humility, -0.4, delay: 300}
    ]
  )
end
