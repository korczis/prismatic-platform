defmodule PrismaticTraits.Personality.Confidence do
  @moduledoc """
  Confidence trait implementation representing a robust belief in one's abilities and decisions.

  This trait reflects a tendency toward assertiveness, self-assurance, and influences decision-making, communication style, and stress responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces self-belief and boosts confidence.
      positive: 1.3,
      # Baseline response, maintaining the current level of confidence.
      neutral: 1.0,
      # Negative interactions may cause a temporary dip in self-assurance.
      negative: 0.7,
      # During conflict, confidence might waver, affecting decisiveness.
      conflict: 0.6
    },
    task_difficulty: %{
      # Confidence boosts with tasks perceived as easy, reinforcing self-efficacy.
      easy: 1.2,
      # Baseline, as tasks align with expected competency levels.
      moderate: 1.0,
      # Facing challenging tasks may test confidence but also foster growth.
      challenging: 0.8,
      # Overwhelming tasks can significantly shake confidence levels.
      overwhelming: 0.5
    },
    social_context: %{
      # Being in a supportive environment greatly enhances confidence.
      supportive: 1.4,
      # Neutral social settings maintain existing confidence levels.
      indifferent: 1.0,
      # Criticism in social settings can undermine confidence.
      critical: 0.6,
      # Competition might either bolster or slightly reduce confidence, depending on outcomes.
      competitive: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :confidence,
    # Reflects a strong baseline intensity indicative of a confident personality
    base_strength: 70,
    description: """
    Confidence represents a strong belief in one's abilities and judgment, characterized by assertiveness and decisiveness.
    It influences how individuals approach challenges, interact with others, and react under stress, often leading to proactive and positive engagement.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Emotional.EmotionalIntelligence,
      PrismaticTraits.Personality.Assertiveness,
      PrismaticTraits.Personality.Optimism
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Insecurity,
      PrismaticTraits.Cognitive.Doubt,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Personality.Pessimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :stress_response,
      :risk_taking,
      :leadership_potential
    ],
    prompt_instructions: """
    Express confidence through assertive and positive communication.

    Specifically:
    - Use strong, affirmative language
    - Frame statements with certainty and clarity
    - Maintain a positive and proactive tone
    - Express emotions with control and self-assurance
    - Approach interactions with an open, yet assertive demeanor
    """,
    state: [
      self_assurance: 0.8,
      decisiveness: 0.75,
      stress_management: 0.7,
      assertiveness: 0.85,
      risk_willingness: 0.65
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Confidence{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Confidence.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Confidence)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence, reinforcing self-assurance and assertiveness.
    %__MODULE__{
      state
      | self_assurance: min(1.0, state.self_assurance + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may cause a temporary dip in confidence, affecting decisiveness.
    %__MODULE__{
      state
      | self_assurance: max(0.2, state.self_assurance - 0.15),
        decisiveness: max(0.2, state.decisiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations challenge stress management, potentially reducing self-assurance.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        self_assurance: max(0.2, state.self_assurance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_risk}) do
    # Successfully taking a risk reinforces confidence, enhancing risk willingness and self-assurance.
    %__MODULE__{
      state
      | risk_willingness: min(1.0, state.risk_willingness + 0.1),
        self_assurance: min(1.0, state.self_assurance + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Confidence.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Confidence.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    self_assurance = Map.get(state, :self_assurance, 0.8)
    _decisiveness = Map.get(state, :decisiveness, 0.75)
    _stress_management = Map.get(state, :stress_management, 0.7)
    _assertiveness = Map.get(state, :assertiveness, 0.85)
    _risk_willingness = Map.get(state, :risk_willingness, 0.65)

    """
    Focus on projecting self-assurance in all communications.

    Specifically:
    - Use language that conveys confidence and certainty
    - Frame discussions positively, highlighting opportunities
    - Maintain calm and composure, even under pressure
    - Emphasize your belief in success and ability to overcome challenges
    - Approach each interaction with an open, yet assertive mindset
    """
  end
end
