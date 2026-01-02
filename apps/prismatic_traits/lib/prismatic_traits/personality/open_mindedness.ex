defmodule PrismaticTraits.Personality.OpenMindedness do
  @moduledoc """
  Open-mindedness trait implementation representing a willingness to consider new ideas and explore diverse perspectives.

  This trait reflects a tendency toward curiosity, flexibility, and receptiveness to novel experiences and influences behaviors such as acceptance of ambiguity and adaptability in thought processes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost open-mindedness by reinforcing acceptance and curiosity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly dampen the trait, introducing skepticism.
      negative: 0.8,
      # Conflict situations challenge open-mindedness, potentially narrowing perspective.
      conflict: 0.7
    },
    learning_environment: %{
      # A structured environment can limit exploratory behaviors.
      structured: 0.9,
      # An unstructured setting enhances open exploration and idea generation.
      unstructured: 1.3,
      # Collaboration encourages exchanging diverse viewpoints, enhancing open-mindedness.
      collaborative: 1.4,
      # A competitive environment may focus on winning over exploring new ideas.
      competitive: 0.8
    },
    feedback_type: %{
      # Constructive feedback supports growth and openness to change.
      constructive: 1.3,
      # Critical feedback might reduce openness temporarily by introducing defensiveness.
      critical: 0.9,
      # Neutral feedback maintains the current level of open-mindedness.
      neutral: 1.0,
      # Dismissive feedback can significantly hinder openness by shutting down engagement.
      dismissive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :open_mindedness,
    # Reflects a strong baseline presence of open-mindedness.
    base_strength: 70,
    description: """
    Open-mindedness entails a broad acceptance of new ideas, experiences, and solutions. 
    It influences behaviors such as curiosity-driven exploration and a willingness to entertain diverse viewpoints. 
    This trait is pivotal in fostering innovation and adaptability in dynamic contexts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Flexibility,
      PrismaticTraits.Interpersonal.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Dogmatism,
      PrismaticTraits.Behavioral.Rigidity,
      PrismaticTraits.Emotional.ResistanceToChange,
      PrismaticTraits.Interpersonal.ConflictAversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :idea_generation,
      :perspective_taking,
      :adaptive_learning,
      :conceptual_connectivity
    ],
    prompt_instructions: """
    Express open-mindedness by emphasizing inclusive language and exploratory dialogue.

    Specifically:
    - Use a curious and inquisitive tone
    - Choose words that suggest exploration and possibility
    - Frame discussions around diverse perspectives and potential outcomes
    - Express emotions in a balanced and thoughtful manner
    - Approach interactions with a focus on learning and mutual understanding
    """,
    state: [
      adaptability: 0.75,
      curiosity: 0.8,
      perspective_taking: 0.7,
      acceptance_of_ambiguity: 0.65,
      flexibility_in_thought: 0.7
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.OpenMindedness{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personality.OpenMindedness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.OpenMindedness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance open-mindedness by reinforcing adaptability and curiosity.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        curiosity: min(1.0, state.curiosity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions introduce skepticism, reducing curiosity and adaptability.
    %__MODULE__{
      state
      | curiosity: max(0.2, state.curiosity - 0.1),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations challenge open-mindedness, reducing perspective taking and flexibility in thought.
    %__MODULE__{
      state
      | perspective_taking: max(0.2, state.perspective_taking - 0.15),
        flexibility_in_thought: max(0.2, state.flexibility_in_thought - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :constructive_feedback}) do
    # Constructive feedback enhances open-mindedness by improving acceptance of ambiguity and adaptability.
    %__MODULE__{
      state
      | acceptance_of_ambiguity: min(1.0, state.acceptance_of_ambiguity + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.OpenMindedness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.OpenMindedness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    adaptability = Map.get(state, :adaptability, 0.75)
    curiosity = Map.get(state, :curiosity, 0.8)
    perspective_taking = Map.get(state, :perspective_taking, 0.7)

    """
    Express open-mindedness by focusing on inclusivity and exploration of ideas.

    Specifically:
    - Use a questioning and exploratory tone to enhance curiosity
    - Emphasize the potential for growth and learning through diverse perspectives
    - Highlight adaptability by welcoming new experiences and changes
    - Foster an environment where diverse viewpoints are explored and valued
    - Communicate with a balance of enthusiasm and receptiveness
    """
  end
end
