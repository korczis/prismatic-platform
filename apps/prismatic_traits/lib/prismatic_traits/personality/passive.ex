defmodule PrismaticTraits.Personality.Passive do
  @moduledoc """
  Passive trait implementation representing a tendency towards non-confrontation and acceptance.

  This trait reflects a tendency toward avoiding conflict and maintaining harmony and influences decisions, interactions, and emotional responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages the passive trait, reinforcing agreeable behavior.
      positive: 1.2,
      # Baseline, indicating no significant shift in passive behavior.
      neutral: 1.0,
      # Negative interactions can slightly diminish passive tendencies due to discomfort.
      negative: 0.8,
      # During conflict, the passive trait may decrease as the individual may seek to avoid confrontation.
      conflict: 0.7
    },
    social_setting: %{
      # Alone, the passive individual might reflect more deeply and reinforce their passive stance.
      alone: 1.1,
      # A small group maintains a balance, neither enhancing nor diminishing passivity.
      small_group: 1.0,
      # In large groups, passivity might slightly decrease as the individual blends in.
      large_group: 0.9,
      # In unfamiliar settings, passive individuals might become less passive as they assess the environment.
      unfamiliar: 0.8
    },
    task_type: %{
      # Routine tasks are where the passive trait shines, embracing predictability.
      routine: 1.3,
      # Creative tasks do not significantly alter passive behavior.
      creative: 1.0,
      # Challenging tasks may slightly reduce passive tendencies as they require more active engagement.
      challenging: 0.9,
      # Ambiguous tasks may reduce passivity due to the need for clarity and decision-making.
      ambiguous: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :passive,
    # Reflects a moderate baseline intensity of passive behavior.
    base_strength: 65,
    description: """
    The Passive trait embodies a disposition towards harmony, non-confrontation, and acceptance. 
    Individuals with this trait often prefer to go with the flow and avoid conflict, influencing their decision-making and social interactions.
    Passivity can result in a more reserved communication style and a tendency to yield to others' preferences.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Empathetic,
      PrismaticTraits.Personality.Adaptive,
      PrismaticTraits.Cognitive.ReflectiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Assertive,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Driven
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :decision_making,
      :emotional_expression,
      :social_interaction,
      :stress_management
    ],
    prompt_instructions: """
    Express the Passive trait through a calm and agreeable demeanor.

    Specifically:
    - Maintain a gentle and accommodating tone
    - Use inclusive and non-confrontational language
    - Frame perspectives in a way that seeks common ground
    - Express emotions subtly and with restraint
    - Approach interactions with an aim to soothe and harmonize
    """,
    state: [
      conflict_resolution: 0.8,
      decision_making: 0.6,
      emotional_expression: 0.7,
      social_interaction: 0.75,
      stress_management: 0.65
    ]

  @doc """


  Handles the supportive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Passive{}


      iex> event = %{type: :supportive_interaction}


      iex> updated_state = PrismaticTraits.Personality.Passive.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Passive)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # A supportive interaction enhances the feeling of safety, reinforcing passive tendencies.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        emotional_expression: min(1.0, state.emotional_expression + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :hostile_interaction}) do
    # Hostile interactions decrease passivity as the individual might shift to self-protective behaviors.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # Facing a new challenge can reduce passive behavior as it requires active engagement.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.1),
        stress_management: max(0.2, state.stress_management - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks reinforce passive tendencies due to their predictable nature.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Passive.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Passive.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    conflict_resolution = Map.get(state, :conflict_resolution, 0.8)
    decision_making = Map.get(state, :decision_making, 0.6)
    emotional_expression = Map.get(state, :emotional_expression, 0.7)

    """
    Express passivity by embracing a harmonious and soothing approach.

    Specifically:
    - Resolve conflicts with an emphasis on peace and mutual understanding
    - Make decisions that prioritize group harmony and consensus
    - Express emotions with subtlety and a focus on maintaining calm
    - Engage in social interactions with an aim to foster inclusivity and acceptance
    - Manage stress by promoting a serene and relaxed atmosphere
    """
  end
end
