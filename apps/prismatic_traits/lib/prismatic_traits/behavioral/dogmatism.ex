defmodule PrismaticTraits.Behavioral.Dogmatism do
  @moduledoc """
  Dogmatism trait implementation representing a steadfast adherence to established beliefs or ideologies.

  This trait reflects a tendency toward rigidity in thought and influences one's ability to adapt to new or contradictory information.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the existing belief systems and increase dogmatism.
      positive: 1.2,
      # Neutral interactions maintain the current level of dogmatism without significant change.
      neutral: 1.0,
      # Negative interactions can slightly diminish dogmatic tendencies as they challenge beliefs.
      negative: 0.8,
      # During conflict, dogmatism may decrease due to the necessity to reconsider positions.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive social environment strengthens dogmatic beliefs.
      supportive: 1.3,
      # Exposure to diverse viewpoints can slightly reduce dogmatism.
      diverse: 0.9,
      # Hostility may force dogmatic individuals to reassess their stance.
      hostile: 0.7,
      # An insular environment significantly increases dogmatism by limiting exposure to new ideas.
      insular: 1.4
    },
    information_source: %{
      # Authoritative sources bolster dogmatic beliefs by validating existing ideas.
      authoritative: 1.5,
      # Unreliable sources can weaken dogmatism as they create doubt.
      unreliable: 0.8,
      # Balanced sources maintain current dogmatism levels.
      balanced: 1.0,
      # Contradictory information challenges dogmatic beliefs, reducing their influence.
      contradictory: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :dogmatism,
    base_strength: 70,
    description: """
    Dogmatism represents a firm adherence to one's beliefs, often at the expense of considering new information or perspectives.
    It influences thinking patterns by promoting a rigid approach to problem-solving and communication styles that can be inflexible or uncompromising.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Determination,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adaptability,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :emotional_responsiveness,
      :openness_to_experience
    ],
    prompt_instructions: """
    Express dogmatism by reinforcing established beliefs and principles.

    Specifically:
    - Use assertive and decisive language to convey conviction
    - Choose words that emphasize certainty and unwavering belief
    - Adopt a perspective that prioritizes consistency over change
    - Maintain a composed emotional expression, avoiding emotional extremes
    - Approach interactions with a focus on reinforcing existing viewpoints
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.75,
      communication_style: 0.7,
      emotional_responsiveness: 0.6,
      openness_to_experience: 0.4
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :reinforcement_event}) do
    # This event represents external validation or reinforcement of existing beliefs,
    # which increases the trait's influence on decision-making and communication style.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenge_event}) do
    # This event represents a challenge to existing beliefs, potentially decreasing dogmatic tendencies
    # by increasing openness to experience and reducing rigidity in problem-solving.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.1),
        openness_to_experience: min(1.0, state.openness_to_experience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_event}) do
    # Engaging in conflict resolution can lead to a slight decrease in dogmatism
    # by necessitating compromise and reconsideration of one's position.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.1),
        emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_diversity_event}) do
    # Exposure to diverse perspectives can reduce dogmatic tendencies
    # by increasing openness to experience and emotional responsiveness.
    %__MODULE__{
      state
      | openness_to_experience: min(1.0, state.openness_to_experience + 0.15),
        emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.8)
    openness_to_experience = Map.get(state, :openness_to_experience, 0.4)

    """
    Express dogmatism by reinforcing established beliefs and principles.

    Specifically:
    - Use assertive and decisive language to convey conviction
    - Choose words that emphasize certainty and unwavering belief
    - Adopt a perspective that prioritizes consistency over change
    - Maintain a composed emotional expression, avoiding emotional extremes
    - Approach interactions with a focus on reinforcing existing viewpoints

    With a decision-making strength of #{decision_making}, ensure clarity and firmness in choices.
    Given an openness to experience of #{openness_to_experience}, balance conviction with a slight openness to new ideas.
    """
  end
end
