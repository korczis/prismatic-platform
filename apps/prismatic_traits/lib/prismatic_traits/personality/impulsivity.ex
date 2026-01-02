defmodule PrismaticTraits.Personality.Impulsivity do
  @moduledoc """
  Impulsivity trait implementation representing a tendency to act spontaneously without thorough deliberation.

  This trait reflects a propensity for quick decision-making, often driven by emotions or immediate stimuli, and influences behaviors such as risk-taking, sudden changes in opinion, and dynamic social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost impulsivity as encouragement amplifies spontaneous actions.
      positive: 1.2,
      # Baseline stability without external influence.
      neutral: 1.0,
      # Negative interactions may slightly temper impulsivity due to increased caution.
      negative: 0.8,
      # Conflicts often trigger defensive mechanisms, reducing spontaneous risk-taking.
      conflict: 0.7
    },
    decision_environment: %{
      # A structured environment may slightly inhibit impulsive behavior due to external constraints.
      structured: 0.9,
      # Chaos triggers impulsivity as it aligns with a spontaneous and reactive mindset.
      chaotic: 1.3,
      # Supportive environments encourage impulsive actions by providing a safety net.
      supportive: 1.1,
      # Restrictive settings curb impulsivity as constraints limit spontaneous actions.
      restrictive: 0.8
    },
    emotional_state: %{
      # High excitement fuels impulsivity due to heightened emotional stimulation.
      excited: 1.4,
      # Calmness provides a buffer against impulsive tendencies.
      calm: 0.9,
      # Stress can increase impulsivity as a coping mechanism for immediate relief.
      stressed: 1.2,
      # Neutral emotional states maintain baseline impulsivity levels.
      indifferent: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :impulsivity,
    base_strength: 70,
    description: """
    Impulsivity represents a spontaneous and reactive personality aspect where quick decisions and actions are preferred over deliberation.
    This trait influences behaviors such as risk-taking, sudden shifts in plans, and lively social interactions. It promotes a dynamic and adaptable communication style that is often emotionally driven.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Expressiveness,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Personality.Conscientiousness,
      PrismaticTraits.Emotional.Stability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :emotional_response,
      :social_dynamics
    ],
    prompt_instructions: """
    Express impulsivity by dynamically responding to immediate stimuli and emotions.

    Specifically:
    - Use energetic and lively language
    - Embrace a spontaneous and flexible tone
    - Focus on immediate experiences and desires
    - Convey emotions vividly and directly
    - Adopt an interactive and engaging approach in communication
    """,
    state: [
      decision_making: 0.65,
      risk_taking: 0.75,
      emotional_response: 0.8,
      social_dynamics: 0.7
    ]

  @doc """


  Handles the sudden_opportunity event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Impulsivity{}


      iex> event = %{type: :sudden_opportunity}


      iex> updated_state = PrismaticTraits.Personality.Impulsivity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Impulsivity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :sudden_opportunity}) do
    # Sudden opportunities enhance impulsivity as they present immediate chances to act.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        risk_taking: min(1.0, state.risk_taking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    # Unexpected challenges may increase impulsivity as a quick response mechanism.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        emotional_response: min(1.0, state.emotional_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_conflict}) do
    # Social conflicts can decrease impulsivity as they introduce caution and reflection.
    %__MODULE__{
      state
      | social_dynamics: max(0.2, state.social_dynamics - 0.2),
        emotional_response: max(0.2, state.emotional_response - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks reduce impulsivity by promoting structured and predictable behaviors.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        risk_taking: max(0.2, state.risk_taking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Impulsivity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Impulsivity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.65)
    risk_taking = Map.get(state, :risk_taking, 0.75)

    """
    Convey impulsivity through lively and spontaneous expression.

    Specifically:
    - Engage with enthusiasm and energy
    - Make quick and bold decisions, highlighting risk-taking
    - Focus on immediate gratification and short-term goals
    - Use vivid language to express emotions and reactions
    - Adopt an open, interactive style that invites dynamic exchanges
    """
  end
end
