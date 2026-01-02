defmodule PrismaticTraits.Social.ResistanceToChange do
  @moduledoc """
  Resistance_to_change trait implementation representing a reluctance to adapt to new situations or ideas.

  This trait reflects a tendency toward maintaining the status quo and influences how individuals respond to novel circumstances, often preferring familiarity over innovation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may slightly ease resistance, encouraging openness to minor changes
      positive: 1.1,
      # Baseline, where no significant change in resistance is observed
      neutral: 1.0,
      # Negative interactions increase resistance as individuals retreat to familiar patterns
      negative: 0.9,
      # During conflict, resistance peaks as individuals cling to known methods and solutions
      conflict: 0.7
    },
    change_environment: %{
      # A stable environment reinforces resistance, as change pressure is low
      stable: 1.3,
      # Dynamic environments challenge resistance by introducing frequent changes
      dynamic: 0.8,
      # Uncertainty intensifies resistance due to fear of the unknown
      uncertain: 0.6,
      # Evolving contexts encourage cautious adaptation, slightly reducing resistance
      evolving: 0.9
    },
    personal_experience: %{
      # Past positive experiences with change can slightly lower resistance
      positive_outcome: 1.2,
      # Negative past experiences heighten resistance to change
      negative_outcome: 0.7,
      # Neutral experiences do not affect the baseline resistance
      neutral_outcome: 1.0,
      # Lack of experience with change fosters apprehension and resistance
      lack_of_experience: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :resistance_to_change,
    base_strength: 70,
    description: """
    This trait represents a strong preference for maintaining existing routines and methods. It influences decision-making patterns, often leading to cautious and conservative approaches. Individuals with this trait may struggle with flexibility and adaptability, preferring tried-and-true methods over experimentation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.PragmaticThinking,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Social.Reliability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.OpenMindedness,
      PrismaticTraits.Social.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :innovation_openness,
      :routine_preference,
      :adaptation_ability
    ],
    prompt_instructions: """
    Express resistance_to_change by focusing on maintaining stability and consistency.

    Specifically:
    - Use a cautious and measured tone
    - Choose language that emphasizes security and reliability
    - Frame perspectives in terms of known outcomes and familiar paths
    - Express reluctance to deviate from established norms
    - Approach interactions with a preference for predictability
    """,
    state: [
      decision_making: 0.75,
      risk_assessment: 0.8,
      innovation_openness: 0.5,
      routine_preference: 0.85,
      adaptation_ability: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_change_experience}) do
    # Positive change experiences slightly reduce resistance by increasing openness
    %__MODULE__{
      state
      | innovation_openness: min(1.0, state.innovation_openness + 0.1),
        adaptation_ability: min(1.0, state.adaptation_ability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_change_experience}) do
    # Negative change experiences reinforce resistance, decreasing openness and adaptability
    %__MODULE__{
      state
      | innovation_openness: max(0.3, state.innovation_openness - 0.2),
        adaptation_ability: max(0.3, state.adaptation_ability - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stable_period}) do
    # Stable periods increase routine preference, reinforcing resistance to change
    %__MODULE__{
      state
      | routine_preference: min(1.0, state.routine_preference + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :dynamic_period}) do
    # Dynamic periods challenge resistance, encouraging adaptability
    %__MODULE__{
      state
      | adaptation_ability: min(1.0, state.adaptation_ability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    _risk_assessment = Map.get(state, :risk_assessment, 0.8)
    innovation_openness = Map.get(state, :innovation_openness, 0.5)
    _routine_preference = Map.get(state, :routine_preference, 0.85)
    _adaptation_ability = Map.get(state, :adaptation_ability, 0.6)

    """
    Express resistance_to_change by focusing on decision-making and innovation openness.

    Specifically:
    - Use a balanced approach in decision-making, weighing options carefully
    - Highlight a moderate openness to new ideas, while preferring proven methods
    - Emphasize the importance of stability and predictability in solutions
    - Communicate with caution, ensuring clarity and reliability
    - Approach novel situations with a deliberate and thoughtful demeanor
    """
  end
end
