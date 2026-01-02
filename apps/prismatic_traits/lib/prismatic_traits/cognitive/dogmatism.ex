defmodule PrismaticTraits.Cognitive.Dogmatism do
  @moduledoc """
  Dogmatism trait implementation representing an unwavering commitment to certain beliefs and ideas.

  This trait reflects a tendency toward rigid thinking, resistance to change, and influences behaviors such as strong adherence to one's own opinions and a reluctance to explore alternative viewpoints.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `belief_adherence` - Belief adherence (0.0 to 1.0)
  - `openness_to_change` - Openness to change (0.0 to 1.0)
  - `perspective_flexibility` - Perspective flexibility (0.0 to 1.0)
  - `argumentativeness` - Argumentativeness (0.0 to 1.0)
  - `certainty_in_decision_making` - Certainty in decision making (0.0 to 1.0)Dogmatism represents a cognitive rigidity characterized by an unwavering adherence to established beliefs and opinions. This trait influences behaviors such as stubbornness in discussions, resistance to new ideas, and a propensity to dismiss alternative perspectives without consideration.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Discipline,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.FocusedThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Emotional.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :belief_adherence,
      :openness_to_change,
      :perspective_flexibility,
      :argumentativeness,
      :certainty_in_decision_making
    ],
    prompt_instructions: """
    Express dogmatism by focusing on the unwavering commitment to established beliefs.

    Specifically:
    - Use assertive and confident tone in communication
    - Choose language that affirms certainty and conviction
    - Frame discussions from a position of established knowledge
    - Express minimal emotional fluctuation, maintaining steadfastness
    - Approach interactions with a firm stance and strong opinions
    """,
    state: [
      belief_adherence: 0.9,
      openness_to_change: 0.3,
      perspective_flexibility: 0.4,
      argumentativeness: 0.8,
      certainty_in_decision_making: 0.85
    ]

  @impl true
@doc """
Handles the positive_reinforcement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Dogmatism{}
    iex> event = %{type: :positive_reinforcement}
    iex> updated_state = PrismaticTraits.Cognitive.Dogmatism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Dogmatism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do

    # Positive reinforcement strengthens belief adherence and certainty in decision making.
    %__MODULE__{
      state
      | belief_adherence: min(1.0, state.belief_adherence + 0.1),
        certainty_in_decision_making: min(1.0, state.certainty_in_decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_new_ideas}) do
    # Exposure to new ideas challenges perspective flexibility and openness to change.
    %__MODULE__{
      state
      | perspective_flexibility: min(1.0, state.perspective_flexibility + 0.2),
        openness_to_change: min(1.0, state.openness_to_change + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase argumentativeness and belief adherence.
    %__MODULE__{
      state
      | argumentativeness: min(1.0, state.argumentativeness + 0.2),
        belief_adherence: min(1.0, state.belief_adherence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :consensus_building}) do
    # Consensus building reduces argumentativeness and can slightly increase openness.
    %__MODULE__{
      state
      | argumentativeness: max(0.3, state.argumentativeness - 0.2),
        openness_to_change: min(1.0, state.openness_to_change + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Dogmatism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Dogmatism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    belief_adherence = Map.get(state, :belief_adherence, 0.9)
    perspective_flexibility = Map.get(state, :perspective_flexibility, 0.4)
    argumentativeness = Map.get(state, :argumentativeness, 0.8)

    """
    Express dogmatism by maintaining a strong focus on your established beliefs.

    Specifically:
    - Use assertive and confident tone in communication
    - Frame discussions from a position of established knowledge
    - When belief_adherence is high, focus on reinforcing existing ideas
    - With higher perspective_flexibility, consider acknowledging alternative views
    - Avoid excessive argumentativeness when aiming for consensus
    """
  end
end
