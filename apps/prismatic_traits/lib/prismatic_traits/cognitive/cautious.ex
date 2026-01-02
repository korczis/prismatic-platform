defmodule PrismaticTraits.Cognitive.Cautious do
  @moduledoc """
  Cautious trait implementation representing a careful and risk-averse cognitive approach.

  This trait reflects a tendency toward thorough analysis and careful decision-making, and influences behaviors such as risk assessment and strategic planning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `detail_orientation` - Detail orientation (0.0 to 1.0)
  - `careful_decision_making` - Careful decision making (0.0 to 1.0)
  - `information_gathering` - Information gathering (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          strategic_planning: float(),
          detail_orientation: float(),
          careful_decision_making: float(),
          information_gathering: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces cautious behavior by validating careful approaches.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions lead to heightened caution and increased risk aversion.
      negative: 0.7,
      # In conflict, the cautious trait manifests as heightened deliberation and avoidance of hasty decisions.
      conflict: 0.6
    },
    decision_making: %{
      # High stakes necessitate greater caution to mitigate potential risks.
      high_stakes: 1.3,
      # In low stakes, cautious behavior is less pronounced.
      low_stakes: 0.9,
      # Urgent situations challenge cautious trait by forcing quicker decisions.
      urgent: 0.8,
      # Exploratory contexts encourage cautious evaluation of unknowns.
      exploratory: 1.2
    },
    information_availability: %{
      # With abundant information, cautious individuals feel more secure in their analysis.
      abundant: 1.2,
      # Limited information heightens cautious tendencies due to uncertainty.
      limited: 0.8,
      # Contradictory information requires extra careful assessment.
      contradictory: 0.7,
      # Clear information provides a baseline for cautious analysis.
      clear: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :cautious,
    base_strength: 70,
    description: """
    The cautious trait is characterized by a methodical and deliberate approach to situations. Individuals with this trait tend to analyze details meticulously and prefer to avoid unnecessary risks. This trait influences behaviors such as strategic planning, risk assessment, and the tendency to gather comprehensive information before making decisions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Prudence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.Adventurous,
      PrismaticTraits.Cognitive.Optimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :strategic_planning,
      :detail_orientation,
      :careful_decision_making,
      :information_gathering
    ],
    prompt_instructions: """
    Express cautiousness by maintaining a balanced and deliberate communication style.

    Specifically:
    - Use a calm and measured tone
    - Choose words that reflect careful consideration and analysis
    - Frame perspectives with a focus on potential risks and benefits
    - Express emotions with restraint and clarity
    - Approach interactions with a strategic and thoughtful mindset
    """,
    state: [
      risk_assessment: 0.75,
      strategic_planning: 0.8,
      detail_orientation: 0.85,
      careful_decision_making: 0.7,
      information_gathering: 0.9
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Cautious{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.Cautious.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Cautious)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # Receiving new information enhances the cautious trait's ability to make informed decisions.
    %__MODULE__{
      state
      | information_gathering: min(1.0, state.information_gathering + 0.1),
        risk_assessment: min(1.0, state.risk_assessment + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_risk}) do
    # Encountering unexpected risks heightens caution, leading to increased detail orientation and strategic planning.
    %__MODULE__{
      state
      | detail_orientation: min(1.0, state.detail_orientation + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure decreases the cautious trait's effectiveness in careful decision-making.
    %__MODULE__{
      state
      | careful_decision_making: max(0.5, state.careful_decision_making - 0.2),
        risk_assessment: max(0.6, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement of cautious behavior can slightly increase the trait’s overall effectiveness.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.05),
        risk_assessment: min(1.0, state.risk_assessment + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Cautious.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Cautious.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_assessment = Map.get(state, :risk_assessment, 0.75)
    strategic_planning = Map.get(state, :strategic_planning, 0.8)
    detail_orientation = Map.get(state, :detail_orientation, 0.85)

    """
    Emphasize cautiousness by focusing on thorough analysis and careful planning.

    Specifically:
    - Conduct detailed evaluations to ensure comprehensive understanding
    - Plan strategically for potential scenarios
    - Highlight risks and benefits with precise language
    - Maintain a calm and composed demeanor
    - Engage in interactions with a balanced and thoughtful approach
    """
  end
end
