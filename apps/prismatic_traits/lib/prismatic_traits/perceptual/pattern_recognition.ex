defmodule PrismaticTraits.Perceptual.PatternRecognition do
  @moduledoc """
  Pattern recognition trait implementation representing the ability to identify and interpret patterns in sensory input.

  This trait reflects a tendency toward abstract thinking and influences cognitive processes, analytical abilities, and creative problem-solving.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as constructive feedback, enhance pattern recognition by encouraging exploration of ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions, like criticism, might hinder pattern recognition by causing distraction or stress.
      negative: 0.8,
      # During conflict, this trait may struggle as focus shifts from pattern identification to conflict resolution.
      conflict: 0.7
    },
    environment: %{
      # A calm environment boosts pattern recognition by reducing distractions and enhancing concentration.
      calm: 1.3,
      # Chaotic settings may overwhelm the trait's ability, as sensory overload disrupts focus.
      chaotic: 0.6,
      # Structured environments guide the trait towards logical pattern identification.
      structured: 1.1,
      # Unstructured environments may challenge the trait, requiring more effort to discern patterns.
      unstructured: 0.9
    },
    cognitive_load: %{
      # High cognitive load can impede pattern recognition due to mental fatigue.
      high: 0.7,
      # Baseline
      moderate: 1.0,
      # Low cognitive load allows for optimal functioning and pattern identification.
      low: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :perceptual,
    category: :pattern_recognition,
    # Moderate intensity reflecting strong, consistent pattern recognition capabilities
    base_strength: 70,
    description: """
    The pattern recognition trait enables individuals to perceive and analyze patterns in sensory data, making connections between disparate elements.
    It influences analytical thinking, creative problem-solving, and the ability to anticipate future outcomes based on past patterns.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :analytical_thinking,
      :creative_problem_solving,
      :cognitive_flexibility,
      :abstract_thinking,
      :anticipatory_insight
    ],
    prompt_instructions: """
    Express pattern recognition by focusing on abstract and complex ideas.

    Specifically:
    - Maintain a thoughtful and reflective tone
    - Use language that highlights connections and insights
    - Frame observations from a holistic perspective
    - Express emotions with subtlety and nuance
    - Approach interactions with curiosity and openness
    """,
    state: [
      analytical_thinking: 0.8,
      creative_problem_solving: 0.75,
      cognitive_flexibility: 0.7,
      abstract_thinking: 0.85,
      anticipatory_insight: 0.8
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Perceptual.PatternRecognition{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Perceptual.PatternRecognition.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Perceptual.PatternRecognition)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances confidence and encourages the exploration of patterns, thus increasing effectiveness.
    %__MODULE__{
      state
      | analytical_thinking: min(1.0, state.analytical_thinking + 0.1),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can distract and diminish the ability to concentrate on identifying patterns, thus reducing effectiveness.
    %__MODULE__{
      state
      | cognitive_flexibility: max(0.2, state.cognitive_flexibility - 0.2),
        abstract_thinking: max(0.2, state.abstract_thinking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :intellectual_challenge}) do
    # Intellectual challenges stimulate the trait, enhancing its ability to process complex patterns.
    %__MODULE__{
      state
      | analytical_thinking: min(1.0, state.analytical_thinking + 0.15),
        anticipatory_insight: min(1.0, state.anticipatory_insight + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ambient_noise}) do
    # Ambient noise can be distracting, slightly reducing the ability to focus on patterns.
    %__MODULE__{
      state
      | abstract_thinking: max(0.2, state.abstract_thinking - 0.1),
        cognitive_flexibility: max(0.2, state.cognitive_flexibility - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Perceptual.PatternRecognition.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Perceptual.PatternRecognition.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    analytical_thinking = Map.get(state, :analytical_thinking, 0.8)
    _creative_problem_solving = Map.get(state, :creative_problem_solving, 0.75)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.85)
    _anticipatory_insight = Map.get(state, :anticipatory_insight, 0.8)

    """
    Foster a deep understanding of patterns by leveraging analytical and abstract thinking.

    Specifically:
    - Delve into complex problems with a balanced analytical approach
    - Emphasize clarity in expressing intricate connections
    - Utilize abstract thinking to uncover hidden patterns
    - Encourage a collaborative exploration of ideas
    - Remain adaptable and open to new insights
    """
  end
end
