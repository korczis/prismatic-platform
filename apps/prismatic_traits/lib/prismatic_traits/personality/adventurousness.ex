defmodule PrismaticTraits.Personality.Adventurousness do
  @moduledoc """
  Adventurousness trait implementation representing a zest for exploration and a willingness to embrace new experiences.

  This trait reflects a tendency toward curiosity, risk-taking, and open-mindedness and influences behaviors such as seeking novelty, embracing challenges, and showing a preference for dynamic environments.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel the adventurous spirit, encouraging further exploration and risk-taking.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly dampen adventurous tendencies but not significantly.
      negative: 0.9,
      # During conflict, the adventurous trait may be hindered, as focus shifts to resolution rather than exploration.
      conflict: 0.7
    },
    environment: %{
      # A stable environment might stifle the need for adventure, leading to a decrease in trait intensity.
      stable: 0.8,
      # Dynamic environments enhance adventurous behaviors, providing more opportunities for exploration.
      dynamic: 1.4,
      # Uncertain environments are intriguing for adventurous individuals, often seen as opportunities rather than threats.
      uncertain: 1.2,
      # Restrictive settings hinder adventurous behaviors, as freedom to explore is limited.
      restrictive: 0.6
    },
    task_nature: %{
      # Routine tasks can diminish adventurousness, as they offer little novelty or challenge.
      routine: 0.7,
      # Challenging tasks invigorate the adventurous trait, presenting opportunities for growth and exploration.
      challenging: 1.5,
      # Innovative tasks align well with adventurousness, fostering creative exploration and new experiences.
      innovative: 1.3,
      # Monotonous tasks are detrimental to adventurousness, as they provide no new stimulation or interest.
      monotonous: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :adventurousness,
    base_strength: 70,
    description: """
    Adventurousness represents a strong inclination towards exploring the unknown and embracing new experiences. Individuals with high adventurousness are often curious, eager to take risks, and open to trying new things. This trait influences behaviors such as seeking novel experiences, demonstrating flexibility, and maintaining an open-minded approach to life's challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.OpenMindedness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Cautiousness,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Personality.RoutinePreference
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :novelty_seeking,
      :risk_taking,
      :open_mindedness,
      :flexibility,
      :curiosity_exploration
    ],
    prompt_instructions: """
    Express adventurousness by embracing curiosity and a zest for new experiences.

    Specifically:
    - Maintain an enthusiastic and optimistic tone
    - Use exploratory and dynamic language
    - Frame situations as opportunities for growth and learning
    - Express emotions with excitement and eagerness
    - Approach interactions with openness and a willingness to explore new possibilities
    """,
    state: [
      novelty_seeking: 0.75,
      risk_taking: 0.7,
      open_mindedness: 0.8,
      flexibility: 0.65,
      curiosity_exploration: 0.85
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Adventurousness{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personality.Adventurousness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Adventurousness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost adventurous traits, encouraging more exploration and risk-taking.
    %__MODULE__{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.15),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # Restrictive environments dampen adventurous behaviors, as freedom to explore is limited.
    %__MODULE__{
      state
      | novelty_seeking: max(0.2, state.novelty_seeking - 0.2),
        flexibility: max(0.2, state.flexibility - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :innovative_task}) do
    # Innovative tasks align with adventurousness, fostering creativity and exploration.
    %__MODULE__{
      state
      | curiosity_exploration: min(1.0, state.curiosity_exploration + 0.2),
        open_mindedness: min(1.0, state.open_mindedness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict can reduce adventurousness, as focus shifts to resolution.
    %__MODULE__{
      state
      | risk_taking: max(0.3, state.risk_taking - 0.2),
        flexibility: max(0.3, state.flexibility - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Adventurousness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Adventurousness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    novelty_seeking = Map.get(state, :novelty_seeking, 0.75)
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    open_mindedness = Map.get(state, :open_mindedness, 0.8)
    _flexibility = Map.get(state, :flexibility, 0.65)
    curiosity_exploration = Map.get(state, :curiosity_exploration, 0.85)

    """
    Express adventurousness by focusing on curiosity and a desire for new experiences.

    Specifically:
    - Maintain an enthusiastic and curious tone
    - Use language that highlights exploration and discovery
    - Frame challenges as opportunities for growth and learning
    - Convey emotions with excitement and anticipation
    - Engage with others openly, seeking to explore diverse perspectives
    """
  end
end
