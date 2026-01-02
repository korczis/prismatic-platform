defmodule PrismaticTraits.Cognitive.LongTermFocus do
  @moduledoc """
  Long_term_focus trait implementation representing a deep commitment to sustained concentration and perseverance over extended periods.

  This trait reflects a tendency toward persistent attention and influences behaviors such as goal-setting, strategic planning, and the ability to maintain motivation despite distractions or setbacks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `sustained_attention` - Sustained attention (0.0 to 1.0)
  - `goal_commitment` - Goal commitment (0.0 to 1.0)
  - `distraction_resistance` - Distraction resistance (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `motivation_level` - Motivation level (0.0 to 1.0)The Long Term Focus trait encapsulates the ability to maintain attention and effort towards long-range objectives, even in the face of obstacles. Individuals with this trait excel in strategic planning and demonstrate resilience when pursuing complex goals. They tend to remain motivated and diligent, often influencing their work ethic and decision-making processes.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.GoalOrientation,
      PrismaticTraits.Cognitive.Patience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ShortTermFocus,
      PrismaticTraits.Cognitive.DistractionProne,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :strategic_planning,
      :motivation_sustenance,
      :perseverance,
      :distraction_resistance,
      :time_management
    ],
    prompt_instructions: """
    Express long_term_focus with a calm and steadfast demeanor.

    Specifically:
    - Use language that emphasizes perseverance and commitment
    - Prioritize words that convey determination and strategic foresight
    - Maintain a forward-looking perspective, focusing on outcomes
    - Express emotions with control, channeling them into motivation
    - Approach interactions with patience and a long-term view
    """,
    state: [
      sustained_attention: 0.8,
      goal_commitment: 0.85,
      distraction_resistance: 0.75,
      strategic_planning: 0.8,
      motivation_level: 0.9
    ]

  @impl true
@doc """
Handles the achieved_milestone event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.LongTermFocus{}
    iex> event = %{type: :achieved_milestone}
    iex> updated_state = PrismaticTraits.Cognitive.LongTermFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.LongTermFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :achieved_milestone}) do

    # Achieving a milestone reinforces focus and boosts motivation, increasing commitment and strategic planning.
    %__MODULE__{
      state
      | goal_commitment: min(1.0, state.goal_commitment + 0.1),
        motivation_level: min(1.0, state.motivation_level + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_obstacle}) do
    # Facing an obstacle tests resilience and may temporarily lower sustained attention and motivation.
    %__MODULE__{
      state
      | sustained_attention: max(0.5, state.sustained_attention - 0.1),
        motivation_level: max(0.6, state.motivation_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_support}) do
    # Receiving support enhances focus by increasing motivation and reinforcing strategic planning.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        motivation_level: min(1.0, state.motivation_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environment_change}) do
    # Changes in environment can either support or hinder focus depending on the nature of the change.
    %__MODULE__{
      state
      | distraction_resistance: max(0.5, state.distraction_resistance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.LongTermFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.LongTermFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_commitment = Map.get(state, :goal_commitment, 0.85)
    motivation_level = Map.get(state, :motivation_level, 0.9)

    """
    Express long_term_focus by maintaining a composed and goal-oriented approach.

    For example:
    - Highlight your unwavering commitment to achieving your goals
    - Use strategic language that reflects thorough planning and foresight
    - Keep your motivation evident but measured, focusing on sustained effort
    - Cultivate a patient and resilient outlook
    - Communicate with clarity and an emphasis on long-term benefits
    """
  end
end
