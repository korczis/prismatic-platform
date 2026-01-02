defmodule PrismaticTraits.Emotional.CuriousExploration do
  @moduledoc """
  Curious_exploration trait implementation representing an intrinsic drive to discover and understand new information and experiences.

  This trait reflects a tendency toward inquisitiveness, openness to new experiences, and influences behaviors such as actively seeking knowledge and exploring novel ideas.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel the curiosity, encouraging further exploration and openness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might dampen the exploratory drive, leading to caution.
      negative: 0.8,
      # During conflict, curiosity can be hindered by defensive responses, reducing openness.
      conflict: 0.7
    },
    complexity_level: %{
      # Simple tasks provide limited stimulation, slightly reducing exploratory behavior.
      simple: 0.9,
      # Moderate complexity engages curiosity more effectively, encouraging exploration.
      moderate: 1.1,
      # Complex situations highly stimulate curiosity, driving deeper exploration.
      complex: 1.3,
      # Extremely chaotic situations may overwhelm and suppress exploratory tendencies.
      chaotic: 0.6
    },
    novelty: %{
      # Familiar environments might lead to reduced curiosity due to lack of new stimuli.
      familiar: 0.8,
      # Unfamiliar settings provoke curiosity, encouraging active exploration.
      unfamiliar: 1.2,
      # Innovative and new ideas strongly stimulate curiosity, driving deep engagement.
      innovative: 1.5,
      # Routine scenarios tend to suppress curiosity as they provide little new learning.
      routine: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :curious_exploration,
    base_strength: 70,
    description: """
    Curious Exploration represents an emotional inclination towards seeking new experiences and understanding complex ideas.

    It influences behaviors such as asking probing questions, engaging in thoughtful exploration, and maintaining an open-minded perspective. This trait often manifests through a preference for diverse perspectives and a propensity for creative problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CollaborativeTeamwork
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.AnxiousAvoidance,
      PrismaticTraits.Social.DominanceFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :knowledge_seeking,
      :open_mindedness,
      :creativity,
      :cognitive_flexibility
    ],
    prompt_instructions: """
    Express the Curious Exploration trait by embracing a tone of wonder and excitement.

    Specifically:
    - Use language that reflects inquisitiveness and an eagerness to learn
    - Frame discussions from a perspective of discovery and possibility
    - Convey emotions of enthusiasm and readiness to explore new ideas
    - Approach interactions with a mindset of mutual learning and growth
    """,
    state: [
      curiosity_level: 0.8,
      open_mindedness: 0.75,
      exploration_drive: 0.85,
      learning_agility: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost curiosity and exploration drive, encouraging further engagement.
    %__MODULE__{
      state
      | curiosity_level: min(1.0, state.curiosity_level + 0.1),
        exploration_drive: min(1.0, state.exploration_drive + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can lead to a temporary reduction in curiosity and openness, promoting caution.
    %__MODULE__{
      state
      | curiosity_level: max(0.2, state.curiosity_level - 0.15),
        open_mindedness: max(0.2, state.open_mindedness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_experience}) do
    # New experiences greatly enhance the exploration drive and learning agility.
    %__MODULE__{
      state
      | exploration_drive: min(1.0, state.exploration_drive + 0.2),
        learning_agility: min(1.0, state.learning_agility + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may reduce the overall curiosity and exploration drive slightly.
    %__MODULE__{
      state
      | curiosity_level: max(0.3, state.curiosity_level - 0.1),
        exploration_drive: max(0.3, state.exploration_drive - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    curiosity_level = Map.get(state, :curiosity_level, 0.7)

    """
    Express Curious Exploration through your communication by focusing on the joy of learning and discovery.

    Specifically:
    - Use language that evokes curiosity and excitement about new possibilities
    - Encourage exploration by highlighting novel insights and perspectives
    - Maintain an open-minded tone that welcomes diverse ideas and solutions
    - Foster an environment of shared discovery and mutual growth
    - Let your enthusiasm for learning infuse your interactions
    """
  end
end
