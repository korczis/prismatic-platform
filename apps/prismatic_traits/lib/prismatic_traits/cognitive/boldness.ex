defmodule PrismaticTraits.Cognitive.Boldness do
  @moduledoc """
  Boldness trait implementation representing a fearless and assertive cognitive approach.

  This trait reflects a tendency toward risk-taking and assertiveness and influences decision-making, problem-solving, and communication styles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `decisive_action` - Decisive action (0.0 to 1.0)
  - `assertive_communication` - Assertive communication (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `leadership_initiation` - Leadership initiation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_taking: float(),
          decisive_action: float(),
          assertive_communication: float(),
          conflict_resolution: float(),
          leadership_initiation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, boldness is reinforced, leading to increased assertiveness.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative interactions, boldness may wane, reducing willingness to take risks.
      negative: 0.7,
      # During conflict, boldness can either escalate assertiveness or lead to a strategic retreat.
      conflict: 0.5
    },
    decision_scenario: %{
      # In high-stakes scenarios, boldness often leads to decisive and confident actions.
      high_stakes: 1.4,
      # In low-stakes scenarios, boldness is present but less pronounced.
      low_stakes: 1.1,
      # Uncertainty can temper boldness, as outcomes are less predictable.
      uncertain_outcome: 0.8,
      # Routine decisions maintain baseline boldness levels.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :boldness,
    # Reflects a high baseline intensity for boldness
    base_strength: 72,
    description: """
    Boldness embodies a fearless and assertive mindset, characterized by a willingness to take risks and make bold decisions.
    It influences how individuals approach challenges, communicate their ideas, and engage with others in various contexts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Optimism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Caution,
      PrismaticTraits.Cognitive.Hesitance,
      PrismaticTraits.Cognitive.Doubt
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_taking,
      :decisive_action,
      :assertive_communication,
      :conflict_resolution,
      :leadership_initiation
    ],
    prompt_instructions: """
    Express boldness with confidence and assertiveness.

    Specifically:
    - Use decisive and commanding language
    - Emphasize a forward-thinking and proactive perspective
    - Convey emotions with strength and conviction
    - Approach interactions with directness and openness
    """,
    state: [
      risk_taking: 0.85,
      decisive_action: 0.8,
      assertive_communication: 0.75,
      conflict_resolution: 0.7,
      leadership_initiation: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Boldness{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Boldness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Boldness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback bolsters boldness, enhancing risk-taking and assertive communication.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.1),
        assertive_communication: min(1.0, state.assertive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism may dampen boldness momentarily, reducing decisive action and leadership initiation.
    %__MODULE__{
      state
      | decisive_action: max(0.5, state.decisive_action - 0.2),
        leadership_initiation: max(0.6, state.leadership_initiation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High-stakes decisions amplify boldness, boosting risk-taking and decisive action.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.15),
        decisive_action: min(1.0, state.decisive_action + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Boldness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Boldness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_taking = Map.get(state, :risk_taking, 0.85)
    decisive_action = Map.get(state, :decisive_action, 0.8)

    """
    Express boldness with a dynamic blend of confidence and assertiveness.

    Focus on:
    - Emphasizing decisive and confident language in communications
    - Highlighting an assertive approach to challenges and decisions
    - Encouraging a proactive stance in problem-solving and leadership
    - Demonstrating resilience in the face of criticism and setbacks
    """
  end
end
