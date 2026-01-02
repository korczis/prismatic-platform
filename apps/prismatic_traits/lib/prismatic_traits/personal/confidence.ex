defmodule PrismaticTraits.Personal.Confidence do
  @moduledoc """
  Confidence trait implementation representing self-assuredness and belief in one's abilities.

  This trait reflects a tendency toward assertiveness and resilience and influences decision-making processes and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence, reinforcing self-belief and assertiveness.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can lower confidence, leading to self-doubt or hesitance.
      negative: 0.7,
      # During conflict, confidence may waver, impacting assertiveness.
      conflict: 0.6
    },
    task_complexity: %{
      # Simple tasks reinforce self-efficacy, subtly boosting confidence.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks can challenge confidence, especially if outcomes are uncertain.
      complex: 0.8,
      # Overwhelming tasks may significantly decrease confidence, leading to stress.
      overwhelming: 0.6
    },
    support_network: %{
      # A strong support network enhances confidence, providing encouragement.
      strong: 1.4,
      # Baseline
      moderate: 1.0,
      # A weak support network might not significantly bolster confidence.
      weak: 0.8,
      # Absence of support can drastically reduce confidence, leading to isolation.
      absent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personal,
    category: :confidence,
    # Reflecting a moderately strong baseline of confidence
    base_strength: 70,
    description: """
    Confidence represents a self-assured and positive mindset that influences how individuals interact with challenges and opportunities.
    It affects decision-making, risk-taking, and communication styles, often encouraging assertive and proactive behaviors.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personal.Resilience,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Personal.Anxiety,
      PrismaticTraits.Cognitive.SelfDoubt,
      PrismaticTraits.Social.Inhibition
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :social_interactions,
      :self_expression,
      :goal_setting
    ],
    prompt_instructions: """
    Express confidence by showcasing a positive and assertive attitude.

    Specifically:
    - Use a decisive and clear tone
    - Choose empowering and positive language
    - Frame statements with a forward-thinking perspective
    - Express emotions with composure and assurance
    - Approach interactions with openness and assertiveness
    """,
    state: [
      self_assurance: 0.75,
      decisiveness: 0.7,
      assertiveness: 0.8,
      adaptability: 0.65,
      resilience: 0.7
    ]

  @doc """


  Handles the achievement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personal.Confidence{}


      iex> event = %{type: :achievement}


      iex> updated_state = PrismaticTraits.Personal.Confidence.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personal.Confidence)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achievements bolster confidence, increasing self-assurance and assertiveness.
    %__MODULE__{
      state
      | self_assurance: min(1.0, state.self_assurance + 0.15),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure}) do
    # Failures can temporarily decrease confidence, affecting decisiveness and resilience.
    %__MODULE__{
      state
      | decisiveness: max(0.2, state.decisiveness - 0.2),
        resilience: max(0.2, state.resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances confidence, boosting adaptability and self-assurance.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        self_assurance: min(1.0, state.self_assurance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism can lower confidence, affecting assertiveness and self-assurance.
    %__MODULE__{
      state
      | assertiveness: max(0.2, state.assertiveness - 0.15),
        self_assurance: max(0.2, state.self_assurance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personal.Confidence.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personal.Confidence.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    self_assurance = Map.get(state, :self_assurance, 0.75)
    assertiveness = Map.get(state, :assertiveness, 0.8)

    """
    Express confidence by focusing on your strengths and maintaining a proactive stance.

    Specifically:
    - Communicate with a tone of assurance and clarity
    - Use language that reflects strength and capability
    - Emphasize a perspective of growth and possibilities
    - Display emotions confidently, even in uncertainty
    - Engage with others assertively and constructively
    """
  end
end
