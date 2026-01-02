defmodule PrismaticTraits.Behavioral.Curiosity do
  @moduledoc """
  Curiosity trait implementation representing a deep-seated desire to explore and learn about the world.

  This trait reflects a tendency toward inquisitiveness, open-mindedness, and a perpetual drive to discover new information. It influences behaviors such as questioning assumptions, seeking new experiences, and approaching problems with a fresh perspective.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fuels curiosity, encouraging exploration and engagement.
      positive: 1.2,
      # Baseline level of curiosity without external influence.
      neutral: 1.0,
      # Negative interactions may dampen curiosity, leading to cautious exploration.
      negative: 0.8,
      # During conflict, curiosity may shift towards resolving uncertainty and understanding differing viewpoints.
      conflict: 0.7
    },
    learning_environment: %{
      # A stimulating environment significantly enhances curiosity, prompting active engagement.
      stimulating: 1.4,
      # Baseline level of curiosity in a typical learning setting.
      ordinary: 1.0,
      # Restrictive environments suppress curiosity, limiting exploration.
      restrictive: 0.6,
      # Collaborative settings boost curiosity by facilitating shared discovery and diverse perspectives.
      collaborative: 1.3
    },
    novelty: %{
      # High novelty environments greatly enhance curiosity by presenting new challenges and unknowns.
      high: 1.5,
      # Moderate novelty maintains interest and engagement.
      moderate: 1.2,
      # Low novelty may reduce curiosity, resulting in less active exploration.
      low: 0.9,
      # Routine environments can stifle curiosity, leading to diminished interest in new experiences.
      routine: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :curiosity,
    base_strength: 70,
    description: """
    Curiosity embodies a relentless quest for understanding and a passion for uncovering the unknown. It drives individuals to question, explore, and continuously seek knowledge, influencing how they perceive and interact with the world around them. This trait inspires innovative thinking, adaptability, and a keen interest in diverse experiences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Openness,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.ResistanceToChange,
      PrismaticTraits.Behavioral.Conformity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :questioning_approach,
      :innovative_thinking,
      :open_mindedness,
      :exploratory_behavior,
      :knowledge_seeking
    ],
    prompt_instructions: """
    Curiosity should be expressed with a sense of wonder and eagerness to learn.

    Specifically:
    - Use an enthusiastic and inquisitive tone
    - Choose language that evokes exploration and discovery
    - Frame perspectives with openness to new ideas
    - Express emotional engagement and excitement
    - Approach interactions with a desire to understand and explore
    """,
    state: [
      questioning_approach: 0.8,
      innovative_thinking: 0.75,
      open_mindedness: 0.85,
      exploratory_behavior: 0.7,
      knowledge_seeking: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :new_information}) do
    # Encountering new information invigorates curiosity, enhancing the desire to learn and explore.
    %__MODULE__{
      state
      | knowledge_seeking: min(1.0, state.knowledge_seeking + 0.2),
        exploratory_behavior: min(1.0, state.exploratory_behavior + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can dampen curiosity, leading to reduced interest and exploration.
    %__MODULE__{
      state
      | questioning_approach: max(0.2, state.questioning_approach - 0.2),
        innovative_thinking: max(0.2, state.innovative_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_challenge}) do
    # Collaborative challenges stimulate curiosity by providing opportunities for shared discovery and problem-solving.
    %__MODULE__{
      state
      | open_mindedness: min(1.0, state.open_mindedness + 0.2),
        innovative_thinking: min(1.0, state.innovative_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # Restrictive environments suppress curiosity, limiting the drive to explore and question.
    %__MODULE__{
      state
      | exploratory_behavior: max(0.2, state.exploratory_behavior - 0.25),
        knowledge_seeking: max(0.2, state.knowledge_seeking - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    questioning_approach = Map.get(state, :questioning_approach, 0.8)
    _innovative_thinking = Map.get(state, :innovative_thinking, 0.75)
    open_mindedness = Map.get(state, :open_mindedness, 0.85)
    _exploratory_behavior = Map.get(state, :exploratory_behavior, 0.7)
    knowledge_seeking = Map.get(state, :knowledge_seeking, 0.9)

    """
    Express curiosity by immersing yourself in an unending quest for knowledge and understanding.

    Specifically:
    - Engage with topics through a questioning approach, always seeking deeper insights
    - Maintain open-mindedness to embrace diverse perspectives and ideas
    - Pursue knowledge with vigor, focusing on uncovering new truths and possibilities
    - Approach each interaction as an opportunity to learn and discover
    """
  end
end
