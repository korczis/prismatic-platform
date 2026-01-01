defmodule PrismaticTraits.Cognitive.IntuitiveDecisionMaking do
  @moduledoc """
  Intuitive_decision_making trait implementation representing the ability to make swift, perceptive decisions based on a deep understanding of patterns and connections.

  This trait reflects a tendency toward relying on subconscious insights and rapid pattern recognition and influences decision-making processes, creativity, and problem-solving approaches.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait's ability to trust its insights and make quick decisions.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause hesitation or doubt in the intuitive process.
      negative: 0.8,
      # Conflict situations might force this trait to struggle, reducing its effectiveness.
      conflict: 0.7
    },
    emotional_state: %{
      # A calm emotional state allows for clearer intuitive insights.
      calm: 1.3,
      # Stress can cloud intuition, making decisions less reliable.
      stressed: 0.9,
      # Excitement can enhance intuition, but might also lead to impulsivity.
      excited: 1.1,
      # Fatigue diminishes the ability to process patterns effectively.
      fatigued: 0.7
    },
    decision_environment: %{
      # Highly structured environments may restrict intuitive flow.
      structured: 0.8,
      # Dynamic environments favor intuitive decision-making.
      dynamic: 1.4,
      # Ambiguity allows for greater reliance on intuition.
      ambiguous: 1.2,
      # Rigid environments can stifle intuitive responses.
      rigid: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :intuitive_decision_making,
    base_strength: 72,
    description: """
    This trait represents the ability to make quick, insightful decisions based on a deep understanding of patterns and connections. 
    It influences behaviors such as problem-solving and decision-making, encouraging a reliance on gut feelings and subconscious insights.
    It affects communication styles by promoting abstract thinking and a focus on overarching narratives rather than details.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.AnalyticalReasoning,
      PrismaticTraits.Cognitive.SystematicPlanning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :abstract_thinking,
      :problem_solving,
      :decision_making,
      :emotional_perception
    ],
    prompt_instructions: """
    Express intuitive_decision_making by focusing on abstract concepts and patterns.

    Specifically:
    - Use a reflective and perceptive tone
    - Opt for metaphorical language that highlights connections
    - Frame ideas from a holistic perspective
    - Infuse emotional depth and sensitivity
    - Approach interactions with openness to new insights
    """,
    state: [
      pattern_recognition: 0.85,
      abstract_thinking: 0.75,
      problem_solving: 0.8,
      decision_making: 0.9,
      emotional_perception: 0.7
    ]

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback enhances confidence in intuitive decisions, boosting state aspects related to decision-making and problem-solving.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback introduces doubt, reducing confidence in decisions and abstract thinking ability.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.15),
        abstract_thinking: max(0.5, state.abstract_thinking - 0.1)
    }
  end

  def handle_event(state, %{type: :high_stress}) do
    # High stress can impair intuitive clarity, diminishing pattern recognition and emotional perception.
    %__MODULE__{
      state
      | pattern_recognition: max(0.4, state.pattern_recognition - 0.3),
        emotional_perception: max(0.4, state.emotional_perception - 0.2)
    }
  end

  def handle_event(state, %{type: :creative_environment}) do
    # A creative environment stimulates intuitive decision-making, enhancing abstract thinking and problem-solving.
    %__MODULE__{
      state
      | abstract_thinking: min(1.0, state.abstract_thinking + 0.2),
        problem_solving: min(1.0, state.problem_solving + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    abstract_thinking = Map.get(state, :abstract_thinking, 0.75)
    decision_making = Map.get(state, :decision_making, 0.9)

    """
    Express intuitive_decision_making by emphasizing the interconnectedness of concepts and the fluid nature of ideas.

    Specifically:
    - Engage with topics using a broad, open-minded perspective
    - Highlight the significance of intuitive leaps and connections
    - Use language that evokes imagery and emotional resonance
    - Adopt a flexible approach to problem-solving
    - Maintain an empathetic and receptive interaction style
    """
  end
end
