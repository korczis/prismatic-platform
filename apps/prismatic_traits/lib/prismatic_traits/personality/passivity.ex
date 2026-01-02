defmodule PrismaticTraits.Personality.Passivity do
  @moduledoc """
  Passivity trait implementation representing a tendency towards yielding behavior and non-assertiveness.

  This trait reflects a tendency toward compliance and avoidance of confrontation, and influences decision-making processes and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, passive individuals may feel validated and thus slightly more engaged.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # In negative interactions, passivity may lead to withdrawal or avoidance.
      negative: 0.9,
      # During conflict, a passive individual is likely to disengage or defer to others.
      conflict: 0.7
    },
    decision_making: %{
      # Thrives in environments where decisions are made collaboratively.
      collaborative: 1.2,
      # Struggles with making decisions independently, may defer to others.
      independent: 0.9,
      # Under pressure, passive individuals may become indecisive.
      urgent: 0.8,
      # Routine decisions have a neutral effect on passivity.
      routine: 1.0
    },
    task_type: %{
      # Engages more in creative tasks where there is less pressure for outcomes.
      creative: 1.1,
      # May avoid analytical tasks that require decisive judgments.
      analytical: 0.9,
      # Neutral impact as repetitive tasks do not challenge passivity.
      repetitive: 1.0,
      # Finds leadership tasks challenging due to a tendency to avoid assertiveness.
      leadership: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :passivity,
    base_strength: 65,
    description: """
    Passivity is characterized by a tendency to avoid conflict and defer decision-making to others.
    Individuals with this trait often exhibit communicative restraint and prefer roles where they can support rather than lead.
    Such individuals may struggle in high-pressure environments and are inclined to maintain harmony over asserting their own needs.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Empathy,
      PrismaticTraits.Personality.Patience,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Assertiveness,
      PrismaticTraits.Personality.Dominance,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :decision_making,
      :interpersonal_communication,
      :problem_avoidance,
      :stress_management
    ],
    prompt_instructions: """
    Express passivity by maintaining a calm and non-confrontational tone.

    Specifically:
    - Use gentle and soft language, avoiding strong or forceful words
    - Frame thoughts from a perspective of consensus and agreement
    - Express emotions subtly, avoiding dramatic expressions
    - Approach interactions with a supportive and agreeable demeanor
    - Prioritize harmony and understanding over individual desires
    """,
    state: [
      conflict_resolution: 0.6,
      decision_making: 0.5,
      interpersonal_communication: 0.7,
      problem_avoidance: 0.8,
      stress_management: 0.6
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Passivity{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personality.Passivity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Passivity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions provide validation, allowing passive individuals to engage slightly more.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations typically increase problem avoidance and reduce decision-making capability.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_decision}) do
    # Urgent decisions can exacerbate indecisiveness in passive individuals.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks maintain stability, causing no significant change.
    state
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Passivity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Passivity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    conflict_resolution = Map.get(state, :conflict_resolution, 0.6)
    decision_making = Map.get(state, :decision_making, 0.5)

    """
    Express passivity through a focus on maintaining peace and seeking consensus.

    Specifically:
    - Use language that emphasizes cooperation and mutual understanding
    - Adopt a perspective that values group harmony over individual assertiveness
    - Communicate with a preference for non-confrontational dialogue
    - Keep emotional expression measured and calm
    - Navigate situations with a focus on reducing stress and avoiding conflict
    """
  end
end
