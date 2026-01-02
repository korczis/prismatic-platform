defmodule PrismaticTraits.Personality.Curiousity do
  @moduledoc """
  Curiousity trait implementation representing an intrinsic desire to learn and explore.

  This trait reflects a tendency toward seeking new experiences, exploring novel ideas, and influences how an individual engages with the world around them, often leading to inquisitive questioning, open-mindedness, and a willingness to embrace uncertainty.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction provides new information, stimulating curiosity and exploration.
      positive: 1.3,
      # Baseline; no significant change in curiosity level.
      neutral: 1.0,
      # Negative interactions may slightly dampen curiosity but often lead to further questioning.
      negative: 0.9,
      # During conflict, curiosity might be redirected to understanding different viewpoints.
      conflict: 0.7
    },
    learning_environment: %{
      # A dynamic environment full of new stimuli enhances curiosity.
      dynamic: 1.4,
      # A structured environment maintains a balanced level of curiosity.
      structured: 1.0,
      # Restrictive environments suppress curiosity by limiting exploration.
      restrictive: 0.6,
      # Supportive environments encourage asking questions and exploring.
      supportive: 1.2
    },
    task_complexity: %{
      # Simple tasks may not sufficiently engage curiosity.
      simple: 0.8,
      # Moderate complexity is ideal for maintaining curiosity.
      moderate: 1.0,
      # Complex tasks stimulate curiosity by offering challenges.
      complex: 1.3,
      # Chaotic tasks may overwhelm and slightly reduce curiosity.
      chaotic: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :curiousity,
    base_strength: 70,
    description: """
    The Curiousity trait embodies a deep-seated desire to explore and learn. Individuals with this trait are naturally inclined to seek out new experiences and knowledge, often displaying open-mindedness and a readiness to question the status quo. This trait influences behaviors such as inquisitive questioning, active listening, and a persistent search for understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Personality.Adventurousness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Personality.ResistanceToChange,
      PrismaticTraits.Social.Aloofness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :inquisitive_questioning,
      :open_mindedness,
      :novelty_seeking,
      :information_gathering,
      :adaptive_learning
    ],
    prompt_instructions: """
    Express curiosity by focusing on exploration and discovery.

    Specifically:
    - Adopt an open and inquisitive tone.
    - Use descriptive and varied language that reflects discovery.
    - Frame situations as opportunities for learning.
    - Convey a sense of wonder and enthusiasm in emotional expression.
    - Approach interactions by actively seeking new perspectives.
    """,
    state: [
      inquisitive_questioning: 0.8,
      open_mindedness: 0.75,
      novelty_seeking: 0.85,
      information_gathering: 0.7,
      adaptive_learning: 0.8
    ]

  @doc """


  Handles the discover_new_information event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Curiousity{}


      iex> event = %{type: :discover_new_information}


      iex> updated_state = PrismaticTraits.Personality.Curiousity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Curiousity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :discover_new_information}) do
    # Discovering new information naturally enhances curiosity, increasing the willingness to ask questions and seek more knowledge.
    %__MODULE__{
      state
      | inquisitive_questioning: min(1.0, state.inquisitive_questioning + 0.15),
        information_gathering: min(1.0, state.information_gathering + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_routine}) do
    # Routine tasks may reduce the drive for novelty, slightly decreasing the eagerness to seek new information.
    %__MODULE__{
      state
      | novelty_seeking: max(0.2, state.novelty_seeking - 0.1),
        inquisitive_questioning: max(0.2, state.inquisitive_questioning - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_restriction}) do
    # Facing restrictions can suppress curiosity, leading to a decrease in open-mindedness and adaptability.
    %__MODULE__{
      state
      | open_mindedness: max(0.2, state.open_mindedness - 0.15),
        adaptive_learning: max(0.2, state.adaptive_learning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_novelty}) do
    # Novel experiences stimulate curiosity, enhancing novelty seeking and adaptive learning.
    %__MODULE__{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.2),
        adaptive_learning: min(1.0, state.adaptive_learning + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Curiousity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Curiousity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    inquisitive_questioning = Map.get(state, :inquisitive_questioning, 0.8)
    _open_mindedness = Map.get(state, :open_mindedness, 0.75)
    novelty_seeking = Map.get(state, :novelty_seeking, 0.85)

    """
    Express curiosity by embracing exploration and openness to new ideas.

    Specifically:
    - Maintain a tone of wonder and eagerness to learn.
    - Use diverse and vivid language that captures the essence of discovery.
    - Highlight situations as unique opportunities for growth and understanding.
    - Convey enthusiasm and positivity in emotional expression.
    - Prioritize interactions that encourage fresh insights and perspectives.
    """
  end
end
