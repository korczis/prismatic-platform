defmodule PrismaticTraits.Behavioral.Adaptive do
  @moduledoc """
  Adaptive trait implementation representing a dynamic and flexible behavioral pattern.

  This trait reflects a tendency toward flexibility and resilience, influencing how individuals adjust to changing environments and situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages adaptability by reinforcing positive change and learning.
      positive: 1.2,
      # Baseline - maintains existing adaptive behaviors without enhancement or detriment.
      neutral: 1.0,
      # Negative interactions may hinder adaptability, leading to resistance to change.
      negative: 0.8,
      # Conflict challenges adaptability, requiring additional effort to maintain flexibility.
      conflict: 0.7
    },
    environmental_change: %{
      # Rapid changes enhance adaptability as quick adjustments are necessary.
      rapid: 1.3,
      # Gradual changes support steady adaptive growth over time.
      gradual: 1.1,
      # Static environments may reduce the necessity for adaptive behaviors.
      static: 0.9,
      # Unpredictability strains adaptability, potentially causing stress.
      unpredictable: 0.6
    },
    emotional_state: %{
      # A calm emotional state supports effective adaptation and flexibility.
      calm: 1.2,
      # Anxiety can reduce adaptability due to heightened stress levels.
      anxious: 0.7,
      # Excitement can enhance adaptability by promoting openness to new experiences.
      excited: 1.1,
      # Fatigue may hinder the ability to adapt due to decreased energy and focus.
      fatigued: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :adaptive,
    base_strength: 70,
    description: """
    The Adaptive trait represents the ability to adjust thoughts, behaviors, and attitudes in response to changing environments and demands. 
    It influences problem-solving, decision-making, and communication styles by promoting flexibility and resilience. 
    Those with high adaptability are often seen as resourceful and open-minded, capable of navigating complex situations effectively.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Resilient,
      PrismaticTraits.Emotional.Empathetic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Behavioral.Stubborn,
      PrismaticTraits.Emotional.Anxious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :communication_style,
      :emotional_resilience,
      :open_mindedness
    ],
    prompt_instructions: """
    Express adaptability by demonstrating openness to change and flexibility in approach.

    Specifically:
    - Maintain a positive and open tone
    - Use language that emphasizes flexibility and resourcefulness
    - Frame experiences as opportunities for growth and learning
    - Express emotions with a balanced and calm demeanor
    - Approach interactions with curiosity and a willingness to adjust
    """,
    state: [
      problem_solving: 0.75,
      decision_making: 0.8,
      communication_style: 0.7,
      emotional_resilience: 0.9,
      open_mindedness: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :environmental_change_rapid}) do
    # Rapid environmental changes require quick adaptation, enhancing problem-solving and decision-making capacities.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        decision_making: min(1.0, state.decision_making + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_state_anxious}) do
    # An anxious emotional state can decrease adaptability, negatively impacting communication and problem-solving.
    %__MODULE__{
      state
      | communication_style: max(0.5, state.communication_style - 0.2),
        emotional_resilience: max(0.6, state.emotional_resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge adaptability, potentially reducing open-mindedness and resilience.
    %__MODULE__{
      state
      | open_mindedness: max(0.6, state.open_mindedness - 0.1),
        emotional_resilience: max(0.7, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    problem_solving = Map.get(state, :problem_solving, 0.75)
    communication_style = Map.get(state, :communication_style, 0.7)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.9)

    """
    Encourage adaptive responses by focusing on problem-solving and effective communication.

    Specifically:
    - Address problems with a flexible mindset, considering various solutions
    - Communicate clearly and adapt language to suit different contexts
    - Balance emotional responses to maintain resilience and openness
    - Approach challenges as opportunities to learn and grow
    - Use adaptive thinking to connect ideas and foster innovation
    """
  end
end
