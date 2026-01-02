defmodule PrismaticTraits.Personality.SelfConfidence do
  @moduledoc """
  Self_confidence trait implementation representing an individual's belief in their own abilities and judgment.

  This trait reflects a tendency toward assertiveness and influences decision-making, communication styles, and resilience in the face of challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster self-confidence, reinforcing belief in one's abilities.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative feedback can slightly diminish self-confidence, leading to self-doubt.
      negative: 0.8,
      # During conflict, self-confidence may waver as individuals question their stance.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks enhance self-assurance by highlighting competence.
      simple: 1.1,
      # Baseline for tasks of moderate difficulty.
      moderate: 1.0,
      # Complex tasks may challenge self-confidence as doubts about capability arise.
      complex: 0.9,
      # Overwhelming tasks can significantly reduce self-confidence.
      overwhelming: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :self_confidence,
    base_strength: 70,
    description: """
    Self-confidence represents the belief in one's abilities and judgment. It influences assertiveness in communication and decision-making.
    Individuals with high self-confidence tend to engage proactively in challenges, communicate assertively, and recover quickly from setbacks.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Assertiveness,
      PrismaticTraits.Personality.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Personality.SelfDoubt,
      PrismaticTraits.Cognitive.Overthinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :assertive_communication,
      :risk_taking,
      :resilience_to_failure,
      :self_perception
    ],
    prompt_instructions: """
    Express self-confidence with conviction and clarity.

    Specifically:
    - Use assertive and positive language
    - Frame challenges as opportunities for growth
    - Emphasize strengths and past successes
    - Project a calm and composed demeanor in interactions
    - Encourage open and direct communication
    """,
    state: [
      decision_making: 0.75,
      assertive_communication: 0.8,
      resilience_to_failure: 0.7,
      self_perception: 0.85
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.SelfConfidence{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.SelfConfidence.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.SelfConfidence)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances self-confidence, reinforcing the belief in one's capabilities.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        assertive_communication: min(1.0, state.assertive_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_criticism}) do
    # Negative criticism can lead to self-doubt, affecting self-confidence adversely.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        assertive_communication: max(0.2, state.assertive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_challenge}) do
    # Facing a complex challenge can test self-confidence, requiring resilience.
    %__MODULE__{
      state
      | resilience_to_failure: max(0.2, state.resilience_to_failure - 0.15),
        self_perception: max(0.2, state.self_perception - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achieving a goal boosts self-confidence, enhancing self-perception.
    %__MODULE__{
      state
      | self_perception: min(1.0, state.self_perception + 0.2),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.SelfConfidence.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.SelfConfidence.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    assertive_communication = Map.get(state, :assertive_communication, 0.8)

    """
    Express self-confidence by highlighting your strengths and past achievements.

    Specifically:
    - Approach decisions with a sense of certainty and resolve
    - Communicate assertively, ensuring clarity and confidence in your statements
    - Leverage past successes to bolster belief in your capabilities
    - Utilize positive and self-assured language in all forms of communication
    - Encourage open dialogues that reflect confidence in your perspectives
    """
  end
end
