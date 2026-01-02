defmodule PrismaticTraits.Moral.SelfInterest do
  @moduledoc """
  Self-interest trait implementation representing a focus on personal benefit and advantage.

  This trait reflects a tendency toward prioritizing one's own needs and influences decision-making, risk-taking behavior, and negotiation strategies.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Increases when interactions are perceived as beneficial to personal goals
      positive: 1.2,
      # Baseline where interactions neither help nor hinder personal objectives
      neutral: 1.0,
      # Decreases when interactions are perceived as detrimental or obstructive
      negative: 0.8,
      # Significantly decreases as conflicts often require compromise or sacrifice
      conflict: 0.7
    },
    decision_making: %{
      # Boosts when decisions are made with thorough analysis of personal gain
      calculated: 1.3,
      # Slightly decreases due to potential oversight in personal benefit evaluation
      impulsive: 0.9,
      # Decreases as collaboration may require sharing benefits with others
      collaborative: 0.8,
      # Significantly decreases as self-interest contrasts with altruistic intentions
      altruistic: 0.6
    },
    stress_level: %{
      # Slightly increases as low stress allows for clearer focus on self-interest
      low: 1.1,
      # Baseline where moderate stress neither significantly helps nor hinders
      moderate: 1.0,
      # Decreases due to stress impairing ability to focus solely on personal gain
      high: 0.7,
      # Significantly decreases as crisis situations demand broader focus and adaptability
      crisis: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :moral,
    category: :self_interest,
    # Reflects a strong baseline intensity for prioritizing self-interest
    base_strength: 70,
    description: """
    The self-interest trait represents a consistent focus on personal goals and benefits. 
    Individuals with this trait often exhibit behaviors that prioritize their own needs and desires, 
    potentially influencing their decision-making strategies and interpersonal interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.SelfPreservation,
      PrismaticTraits.Behavioral.Ambition
    ],
    opposing_traits: [
      PrismaticTraits.Moral.Altruism,
      PrismaticTraits.Cognitive.CollaborativeThinking,
      PrismaticTraits.Emotional.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :negotiation_strategy,
      :personal_goals,
      :interpersonal_dynamics
    ],
    prompt_instructions: """
    Express self-interest by emphasizing personal benefits and advantages.

    Specifically:
    - Use assertive and confident language
    - Focus on personal gains and outcomes
    - Frame discussions from a personal benefit perspective
    - Employ calculated emotional expressions to influence outcomes
    - Approach interactions with a strategic mindset
    """,
    state: [
      personal_gain_focus: 0.8,
      risk_tolerance: 0.75,
      negotiation_aggressiveness: 0.7,
      decision_bias: 0.85,
      empathy_suppression: 0.6
    ]

  @doc """


  Handles the personal_success event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Moral.SelfInterest{}


      iex> event = %{type: :personal_success}


      iex> updated_state = PrismaticTraits.Moral.SelfInterest.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Moral.SelfInterest)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :personal_success}) do
    # Personal success reinforces self-interest by validating the focus on personal goals.
    %__MODULE__{
      state
      | # Success boosts focus on personal gain
        personal_gain_focus: min(1.0, state.personal_gain_focus + 0.1),
        # Success encourages assertiveness
        negotiation_aggressiveness: min(1.0, state.negotiation_aggressiveness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_failure}) do
    # Team failure may lead to a re-evaluation of collaborative efforts, increasing self-interest focus.
    %__MODULE__{
      state
      | # Failure may shift focus toward individual efforts
        personal_gain_focus: min(1.0, state.personal_gain_focus + 0.15),
        # Failure can suppress empathy in favor of self-preservation
        empathy_suppression: min(1.0, state.empathy_suppression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolution of conflict requires compromise, which may temporarily reduce self-interest aspects.
    %__MODULE__{
      state
      | # Compromise reduces aggressiveness
        negotiation_aggressiveness: max(0.2, state.negotiation_aggressiveness - 0.1),
        # Conflict resolution requires empathy
        empathy_suppression: max(0.2, state.empathy_suppression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :altruistic_action}) do
    # Engaging in altruistic actions can reduce the focus on self-interest by shifting priorities.
    %__MODULE__{
      state
      | # Altruism shifts focus away from personal gain
        personal_gain_focus: max(0.2, state.personal_gain_focus - 0.2),
        # Altruism enhances empathy, reducing suppression
        empathy_suppression: max(0.2, state.empathy_suppression - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Moral.SelfInterest.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Moral.SelfInterest.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    personal_gain_focus = Map.get(state, :personal_gain_focus, 0.8)
    _risk_tolerance = Map.get(state, :risk_tolerance, 0.75)
    _negotiation_aggressiveness = Map.get(state, :negotiation_aggressiveness, 0.7)
    _decision_bias = Map.get(state, :decision_bias, 0.85)
    _empathy_suppression = Map.get(state, :empathy_suppression, 0.6)

    """
    Emphasize self-interest by highlighting personal benefits and advantages.

    Specifically:
    - Use language that underscores personal benefits and achievements
    - Maintain a confident and assertive tone
    - Frame discussions with a focus on personal outcomes and advantages
    - Strategically use emotional expressions to influence interactions
    - Approach conversations with a calculated, goal-oriented mindset
    """
  end
end
