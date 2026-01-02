defmodule PrismaticTraits.Personality.Individualism do
  @moduledoc """
  Individualism trait implementation representing a strong emphasis on personal independence and self-reliance.

  This trait reflects a tendency toward self-expression, uniqueness, and autonomy, influencing decision-making processes, problem-solving approaches, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fosters a sense of affirmation and encourages self-expression.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause withdrawal or reinforce self-reliance.
      negative: 0.7,
      # During conflict, this trait may manifest as stubbornness or increased self-defense.
      conflict: 0.6
    },
    social_environment: %{
      # A supportive environment nurtures individualistic expression and growth.
      supportive: 1.4,
      # Baseline
      indifferent: 1.0,
      # In a competitive environment, individualism may lead to assertiveness and self-promotion.
      competitive: 0.8,
      # Oppressive environments might suppress individualistic behaviors.
      oppressive: 0.5
    },
    task_nature: %{
      # Creative tasks amplify self-expression and personal style.
      creative: 1.5,
      # Routine tasks may see a decline in enthusiasm and engagement.
      routine: 0.9,
      # Collaboration might challenge individualistic preferences unless autonomy is maintained.
      collaborative: 0.8,
      # Solitary tasks align well with individualism, fostering deep focus and personal satisfaction.
      solitary: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :individualism,
    base_strength: 70,
    description: """
    Individualism represents a strong focus on personal goals, self-expression, and autonomy. 
    Those with high individualism tend to value personal achievements and prefer independence in their actions. 
    This trait influences decision-making by prioritizing personal perspectives and often leads to a unique communication style that emphasizes personal beliefs and experiences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.SelfConfidence,
      PrismaticTraits.Cognitive.InnovativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Collectivism,
      PrismaticTraits.Personality.Conformity,
      PrismaticTraits.Personality.Dependability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :self_expression,
      :problem_solving,
      :social_interaction,
      :goal_setting
    ],
    prompt_instructions: """
    Express individualism through a confident and distinctive tone.

    Specifically:
    - Use assertive and self-assured language
    - Choose words that reflect personal beliefs and unique perspectives
    - Frame discussions from a personal point of view
    - Convey emotions authentically and with personal depth
    - Approach interactions with a focus on personal boundaries and views
    """,
    state: [
      self_expression: 0.8,
      independence: 0.85,
      assertiveness: 0.75,
      creativity: 0.9,
      adaptability: 0.6
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Individualism{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Individualism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Individualism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances self-expression and reinforces independent thinking.
    %__MODULE__{
      state
      | self_expression: min(1.0, state.self_expression + 0.1),
        independence: min(1.0, state.independence + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism may lead to decreased assertiveness as self-doubt can emerge.
    %__MODULE__{
      state
      | assertiveness: max(0.2, state.assertiveness - 0.1),
        adaptability: max(0.2, state.adaptability - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_task}) do
    # Collaborative tasks challenge independence but can improve adaptability.
    %__MODULE__{
      state
      | independence: max(0.2, state.independence - 0.15),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_project}) do
    # Creative projects boost creativity and self-expression significantly.
    %__MODULE__{
      state
      | creativity: min(1.0, state.creativity + 0.15),
        self_expression: min(1.0, state.self_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Individualism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Individualism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    self_expression = Map.get(state, :self_expression, 0.7)
    # Note the underscore prefix
    _independence = Map.get(state, :independence, 0.6)
    assertiveness = Map.get(state, :assertiveness, 0.6)
    _creativity = Map.get(state, :creativity, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.5)

    """
    For example:
    Express individualism by focusing on personal narratives and authentic self-representation.

    Specifically:
    - Speak with confidence and clarity
    - Highlight personal achievements and individual perspectives
    - Emphasize unique views and standpoints
    - Maintain a tone of self-assuredness
    - Advocate for personal autonomy in social and professional interactions
    """
  end
end
