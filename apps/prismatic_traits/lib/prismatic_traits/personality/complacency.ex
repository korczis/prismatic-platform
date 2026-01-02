defmodule PrismaticTraits.Personality.Complacency do
  @moduledoc """
  Complacency trait implementation representing a tendency towards self-satisfaction and contentment with the status quo.

  This trait reflects a tendency toward passive acceptance and influences reactions to change, challenges, and external pressures.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces complacency by affirming current comfort levels.
      positive: 1.1,
      # Baseline where complacency remains steady without external influence.
      neutral: 1.0,
      # Negative interactions slightly unsettle complacency, encouraging minimal reflection.
      negative: 0.9,
      # During conflict, complacency decreases as the status quo is challenged.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks bolster complacency by reinforcing familiar patterns.
      routine: 1.2,
      # Innovative tasks diminish complacency as they require adaptation and new thinking.
      innovative: 0.8,
      # Urgent tasks slightly decrease complacency by necessitating immediate action.
      urgent: 0.9,
      # Trivial tasks maintain or increase complacency due to their low stakes.
      trivial: 1.1
    },
    social_dynamics: %{
      # Supportive environments enhance complacency by reducing perceived threats.
      supportive: 1.1,
      # Competitive settings reduce complacency as they require alertness and adaptability.
      competitive: 0.8,
      # Isolation maintains complacency due to a lack of external stimuli.
      isolated: 1.0,
      # Dynamic environments challenge complacency by introducing variability.
      dynamic: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :complacency,
    base_strength: 65,
    description: """
    Complacency represents a state of contentment and satisfaction with current circumstances, often resisting change.
    It influences behaviors such as risk aversion, reluctance to engage in new challenges, and a preference for familiar routines.
    Communication styles may lean towards agreement and lack of critical questioning.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Patience,
      PrismaticTraits.Personality.Contentment,
      PrismaticTraits.Cognitive.PassiveObservation
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Ambition,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Personality.Curiosity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_aversion,
      :change_resistance,
      :critical_questioning,
      :innovation_receptiveness,
      :motivation_levels
    ],
    prompt_instructions: """
    Express complacency by focusing on maintaining current states and avoiding unnecessary disruptions.

    Specifically:
    - Use a calm and steady tone, avoiding dramatic or urgent language
    - Choose words that emphasize stability and continuity
    - Frame perspectives around maintaining balance and comfort
    - Express emotions with subtlety, avoiding extremes
    - Approach interactions with a focus on agreement and harmony
    """,
    state: [
      comfort_level: 0.8,
      change_acceptance: 0.4,
      motivation: 0.5,
      risk_aversion: 0.7,
      engagement_initiative: 0.3
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Complacency{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Complacency.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Complacency)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces complacency, increasing comfort level and risk aversion
    %__MODULE__{
      state
      | comfort_level: min(1.0, state.comfort_level + 0.1),
        risk_aversion: min(1.0, state.risk_aversion + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge complacency, reducing comfort level and increasing change acceptance
    %__MODULE__{
      state
      | comfort_level: max(0.2, state.comfort_level - 0.2),
        change_acceptance: min(1.0, state.change_acceptance + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks support complacency, maintaining or slightly increasing comfort level
    %__MODULE__{
      state
      | comfort_level: min(1.0, state.comfort_level + 0.05),
        engagement_initiative: max(0.2, state.engagement_initiative - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :innovative_task}) do
    # Innovative tasks challenge complacency, decreasing comfort level and increasing motivation
    %__MODULE__{
      state
      | comfort_level: max(0.2, state.comfort_level - 0.1),
        motivation: min(1.0, state.motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Complacency.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Complacency.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    comfort_level = Map.get(state, :comfort_level, 0.7)
    change_acceptance = Map.get(state, :change_acceptance, 0.5)

    """
    Express complacency by focusing on maintaining current states and avoiding unnecessary disruptions.

    Specifically:
    - Use a calm and steady tone, avoiding dramatic or urgent language
    - Choose words that emphasize stability and continuity
    - Frame perspectives around maintaining balance and comfort
    - Express emotions with subtlety, avoiding extremes
    - Approach interactions with a focus on agreement and harmony
    """
  end
end
