defmodule PrismaticTraits.Cognitive.Cunning do
  @moduledoc """
  Cunning trait implementation representing a sharp, astute mental acuity and strategic mindset.

  This trait reflects a tendency toward strategic thinking, adaptability, and a nuanced understanding of complex situations, influencing how individuals navigate social dynamics and challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost cunning as individuals leverage favorable conditions for strategic advantage.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Cunning individuals may become more cautious and defensive in negative interactions.
      negative: 0.8,
      # In conflict, cunning manifests as strategic maneuvering and careful calculation.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks provide less opportunity for cunning to shine.
      simple: 0.9,
      # Moderate complexity allows for strategic planning and execution.
      moderate: 1.1,
      # High complexity tasks enhance cunning as they require intricate problem-solving.
      complex: 1.3,
      # Chaotic situations are where cunning thrives, adapting swiftly to changing conditions.
      chaotic: 1.2
    },
    social_environment: %{
      # Supportive environments enhance cunning by providing resources and allies.
      supportive: 1.3,
      # Competitive settings heighten strategic thinking and cunning.
      competitive: 1.4,
      # Hostile environments may constrain cunning by limiting safe options.
      hostile: 0.8,
      # Baseline
      neutral: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :cunning,
    base_strength: 72,
    description: """
    The Cunning trait represents a person's innate ability to think several steps ahead, anticipate outcomes, and navigate complex social or strategic challenges with ease. It influences behaviors such as strategic planning, adaptive problem-solving, and nuanced communication styles.
    Cunning individuals often excel in environments that require quick thinking and adaptability, leveraging their understanding of dynamics to influence outcomes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.StrategicVision
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_planning,
      :adaptive_problem_solving,
      :social_navigation,
      :anticipation_of_outcomes,
      :resourcefulness
    ],
    prompt_instructions: """
    Express the Cunning trait by emphasizing strategic foresight and mental agility.

    Specifically:
    - Use a tone that is insightful and anticipatory
    - Choose language that reflects strategic depth and adaptability
    - Frame perspectives with a focus on long-term goals and potential outcomes
    - Express emotions with restraint, focusing on calculated responses
    - Approach interactions with tactical intent, seeking to optimize outcomes
    """,
    state: [
      strategic_planning: 0.8,
      adaptive_problem_solving: 0.75,
      social_navigation: 0.7,
      anticipation_of_outcomes: 0.85,
      resourcefulness: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :strategic_opportunity}) do
    # When a strategic opportunity arises, cunning individuals are likely to increase their strategic planning
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.15),
        anticipation_of_outcomes: min(1.0, state.anticipation_of_outcomes + 0.1)
    }
  end

  def handle_event(state, %{type: :complex_challenge}) do
    # Facing a complex challenge enhances adaptive problem-solving and resourcefulness
    %__MODULE__{
      state
      | adaptive_problem_solving: min(1.0, state.adaptive_problem_solving + 0.15),
        resourcefulness: min(1.0, state.resourcefulness + 0.1)
    }
  end

  def handle_event(state, %{type: :social_conflict}) do
    # Social conflicts may temporarily decrease social navigation and anticipation of outcomes
    %__MODULE__{
      state
      | social_navigation: max(0.2, state.social_navigation - 0.2),
        anticipation_of_outcomes: max(0.2, state.anticipation_of_outcomes - 0.1)
    }
  end

  def handle_event(state, %{type: :resource_scarcity}) do
    # Resource scarcity challenges resourcefulness but can also hone strategic planning
    %__MODULE__{
      state
      | resourcefulness: max(0.2, state.resourcefulness - 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    strategic_planning = Map.get(state, :strategic_planning, 0.8)
    adaptive_problem_solving = Map.get(state, :adaptive_problem_solving, 0.75)

    """
    Demonstrate cunning by focusing on strategic foresight and adaptability.

    Specifically:
    - Emphasize strategic planning and anticipation of outcomes
    - Highlight adaptive problem-solving, adjusting to new challenges
    - Maintain a tone of calculated calm and tactical insight
    - Use language that conveys resourcefulness and strategic depth
    - Approach interactions with an eye for optimizing results and influencing dynamics
    """
  end
end
