defmodule PrismaticTraits.Behavioral.Insecure do
  @moduledoc """
  Insecure trait implementation representing a deep-seated tendency towards self-doubt and lack of confidence.

  This trait reflects a tendency toward apprehension, sensitivity to criticism, and influences behaviors such as avoidance of decision-making and hesitancy in social situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide temporary reassurance, slightly boosting confidence.
      positive: 1.1,
      # Baseline; neutral interactions neither harm nor help insecurity.
      neutral: 1.0,
      # Negative interactions exacerbate self-doubt, leading to withdrawal.
      negative: 0.7,
      # Conflict situations heighten insecurity, often resulting in avoidance or over-apologizing.
      conflict: 0.6
    },
    social_environment: %{
      # A supportive environment temporarily bolsters confidence, reducing insecurity.
      supportive: 1.3,
      # Indifference maintains the status quo, not affecting insecurity levels.
      indifferent: 1.0,
      # Criticism heavily impacts insecurity, leading to increased self-doubt.
      critical: 0.5,
      # Competitiveness can lead to feelings of inadequacy, worsening insecurity.
      competitive: 0.6
    },
    task_difficulty: %{
      # Completing easy tasks boosts confidence, reducing insecurity slightly.
      easy: 1.2,
      # Moderate tasks maintain current levels of insecurity.
      moderate: 1.0,
      # Challenging tasks increase self-doubt, as success feels uncertain.
      challenging: 0.8,
      # Overwhelming tasks magnify feelings of inadequacy and insecurity.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :insecure,
    # Reflects a moderately high baseline intensity for insecurity.
    base_strength: 70,
    description: """
    The Insecure trait is characterized by a pervasive sense of self-doubt and a tendency to question one's capabilities. Individuals with this trait may exhibit behaviors such as avoidance of challenging situations, reluctance to assert themselves, and a heightened sensitivity to criticism. This trait often influences communication styles, leading to hedging language and excessive apologizing.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathetic,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Confident,
      PrismaticTraits.Behavioral.Assertive,
      PrismaticTraits.Emotional.Resilient
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :social_interactions,
      :self_expression,
      :risk_taking,
      :problem_solving
    ],
    prompt_instructions: """
    Express insecurity through tentative language and a cautious tone.

    Specifically:
    - Use language that reflects uncertainty and self-doubt
    - Avoid definitive statements; instead, hedge with qualifiers
    - Frame perspectives as questions or possibilities rather than assertions
    - Allow emotional vulnerability to show in expressions
    - Approach interactions with a degree of hesitancy and deference
    """,
    state: [
      self_doubt: 0.8,
      social_anxiety: 0.7,
      avoidance_behavior: 0.75,
      reassurance_seeking: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback provides a temporary boost to self-confidence, reducing self-doubt and anxiety.
    %__MODULE__{
      state
      | self_doubt: max(0.0, state.self_doubt - 0.2),
        social_anxiety: max(0.0, state.social_anxiety - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism exacerbates feelings of inadequacy, increasing self-doubt and triggering avoidance behavior.
    %__MODULE__{
      state
      | self_doubt: min(1.0, state.self_doubt + 0.3),
        avoidance_behavior: min(1.0, state.avoidance_behavior + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions help mitigate anxiety and reduce the need for reassurance.
    %__MODULE__{
      state
      | social_anxiety: max(0.0, state.social_anxiety - 0.15),
        reassurance_seeking: max(0.0, state.reassurance_seeking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations increase stress and insecurity, leading to heightened avoidance behavior.
    %__MODULE__{
      state
      | self_doubt: min(1.0, state.self_doubt + 0.2),
        avoidance_behavior: min(1.0, state.avoidance_behavior + 0.25)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_doubt = Map.get(state, :self_doubt, 0.8)
    social_anxiety = Map.get(state, :social_anxiety, 0.7)

    """
    Express insecurity by focusing on cautious and tentative communication.

    Specifically:
    - Acknowledge self-doubt by avoiding absolute statements, preferring speculative language
    - Convey social anxiety through hesitant and deferential tones
    - Allow emotional vulnerability to be evident, reflecting an openness to reassurance
    - Approach problem-solving with a focus on potential pitfalls and uncertainties
    - Frame interactions as opportunities for support and understanding
    """
  end
end
