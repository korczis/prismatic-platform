defmodule PrismaticTraits.Affective.Kindness do
  @moduledoc """
  Kindness trait implementation representing a deep-seated inclination towards empathy, compassion, and consideration for others.

  This trait reflects a tendency toward understanding and supportive behaviors and influences how individuals respond to others' needs, emotions, and circumstances.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as a warm conversation or act of helping, enhances kindness.
      positive: 1.2,
      # Baseline level of kindness remains stable during neutral interactions.
      neutral: 1.0,
      # Kindness might decrease when faced with negativity, but empathy still prevails.
      negative: 0.8,
      # During conflict, kindness may struggle but strives to find common ground and understanding.
      conflict: 0.7
    },
    emotional_climate: %{
      # In a supportive climate, kindness flourishes and is more readily expressed.
      supportive: 1.3,
      # Indifference keeps kindness at its baseline level, neither enhancing nor diminishing it.
      indifferent: 1.0,
      # Hostility challenges kindness, often leading to a reduced expression of compassionate behaviors.
      hostile: 0.6,
      # Collaborative environments boost kindness significantly, encouraging cooperation and mutual respect.
      collaborative: 1.4
    },
    personal_state: %{
      # Stress can suppress kindness as personal resources are strained.
      stressed: 0.7,
      # A relaxed state enhances the expression of kindness, making it more natural.
      relaxed: 1.2,
      # When overwhelmed, kindness may be overshadowed by other pressing concerns.
      overwhelmed: 0.6,
      # Contentment fosters a stronger expression of kindness, promoting positive interactions.
      content: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :kindness,
    base_strength: 70,
    description: """
    Kindness represents a genuine concern and care for others, characterized by empathy, patience, and understanding.
    It influences behaviors such as offering help without expecting anything in return, showing empathy in conversations, and maintaining a positive, supportive communication style even during adversity.
    """,
    compatible_traits: [
      PrismaticTraits.Affective.Empathy,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Communicative.ActiveListening,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Anger,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Communicative.Aggression,
      PrismaticTraits.Social.Competition
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :supportive_communication,
      :conflict_resolution,
      :empathetic_understanding,
      :altruistic_behavior,
      :relationship_building
    ],
    prompt_instructions: """
    Express kindness by emphasizing empathy and understanding in interactions.

    Specifically:
    - Use a warm and gentle tone that conveys genuine care
    - Choose words that promote encouragement and support
    - Frame situations from a compassionate perspective, considering others' feelings
    - Show emotional warmth and patience in your expressions
    - Approach interactions with a focus on collaboration and mutual benefit
    """,
    state: [
      emotional_responsiveness: 0.85,
      supportive_communication: 0.9,
      conflict_resolution: 0.75,
      empathetic_understanding: 0.88,
      altruistic_behavior: 0.8
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Kindness{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Affective.Kindness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Kindness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance kindness, boosting the ability to respond emotionally and communicate supportively.
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        supportive_communication: min(1.0, state.supportive_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflicts, kindness might be challenged, leading to a slight reduction in supportive communication.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.1),
        supportive_communication: max(0.7, state.supportive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_task}) do
    # Collaborative tasks enhance kindness, improving empathetic understanding and altruistic behavior.
    %__MODULE__{
      state
      | empathetic_understanding: min(1.0, state.empathetic_understanding + 0.1),
        altruistic_behavior: min(1.0, state.altruistic_behavior + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :hostile_environment}) do
    # Hostile environments suppress kindness, reducing emotional responsiveness and altruistic behavior.
    %__MODULE__{
      state
      | emotional_responsiveness: max(0.6, state.emotional_responsiveness - 0.2),
        altruistic_behavior: max(0.6, state.altruistic_behavior - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Kindness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Kindness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.85)
    supportive_communication = Map.get(state, :supportive_communication, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    _empathetic_understanding = Map.get(state, :empathetic_understanding, 0.88)
    altruistic_behavior = Map.get(state, :altruistic_behavior, 0.8)

    """
    Express kindness by allowing your emotional sensitivity to guide your interactions.

    Specifically:
    - Maintain a warm and nurturing tone to enhance supportive communication
    - Focus on actions that reflect your altruistic nature, helping others selflessly
    - Use empathetic language that resonates with others' feelings and experiences
    - Encourage openness and understanding to foster positive relationships
    - Prioritize collaboration and cooperation to create a harmonious environment
    """
  end
end
