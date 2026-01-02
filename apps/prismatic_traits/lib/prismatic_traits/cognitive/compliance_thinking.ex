defmodule PrismaticTraits.Cognitive.ComplianceThinking do
  @moduledoc """
  Compliance_thinking trait implementation representing a cognitive inclination towards adherence to established rules and procedures.

  This trait reflects a tendency toward structured thinking, rule-following, and influences behaviors such as decision-making and problem-solving within defined guidelines.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `rule_adherence` - Rule adherence (0.0 to 1.0)
  - `decision_making_precision` - Decision making precision (0.0 to 1.0)
  - `problem_solving_structure` - Problem solving structure (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          rule_adherence: float(),
          decision_making_precision: float(),
          problem_solving_structure: float(),
          communication_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as receiving clear instructions, enhances this trait's effectiveness in maintaining compliance.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions, like ambiguous guidelines, decrease the trait's influence.
      negative: 0.8,
      # During conflict, this trait may struggle to assert its usual adherence to rules.
      conflict: 0.7
    },
    organizational_structure: %{
      # A hierarchical structure amplifies this trait's alignment with authority.
      hierarchical: 1.3,
      # A flat structure may slightly reduce the trait's inclination to comply.
      flat: 0.9,
      # Chaos in organization significantly undermines compliance thinking.
      chaotic: 0.6,
      # Well-defined structures support and enhance compliance thinking.
      structured: 1.1
    },
    task_nature: %{
      # Routine tasks bolster this trait by reinforcing familiar procedures.
      routine: 1.4,
      # Creative tasks may challenge this trait, reducing its influence.
      creative: 0.7,
      # Baseline for tasks requiring critical thinking.
      critical: 1.0,
      # Urgency may pressure the trait, causing a slight reduction in compliance.
      urgent: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :compliance_thinking,
    base_strength: 70,
    description: """
    Compliance thinking is characterized by a strong preference for following established rules and guidelines.
    It influences behaviors such as decision-making, ensuring actions align with predefined standards and procedures.
    This trait often manifests in communication styles that emphasize clarity, precision, and adherence to protocols.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.OrganizationalThinking,
      PrismaticTraits.Cognitive.RiskAversion
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.InnovativeThinking,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Cognitive.SpontaneousThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :rule_adherence,
      :risk_management
    ],
    prompt_instructions: """
    Express compliance_thinking by emphasizing adherence to established norms and protocols.

    Specifically:
    - Maintain a formal and precise tone
    - Use clear and unambiguous language
    - Frame ideas within existing frameworks and rules
    - Express emotions through logical reasoning and structured arguments
    - Approach interactions with a focus on cooperation and consensus
    """,
    state: [
      rule_adherence: 0.85,
      decision_making_precision: 0.75,
      problem_solving_structure: 0.8,
      communication_clarity: 0.9
    ]

  @impl true
@doc """
Handles the receive_clear_instructions event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ComplianceThinking{}
    iex> event = %{type: :receive_clear_instructions}
    iex> updated_state = PrismaticTraits.Cognitive.ComplianceThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ComplianceThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :receive_clear_instructions}) do

    # Receiving clear instructions enhances the trait's adherence to rules and precision in decision making.
    %__MODULE__{
      state
      | rule_adherence: min(1.0, state.rule_adherence + 0.1),
        decision_making_precision: min(1.0, state.decision_making_precision + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_ambiguity}) do
    # Encountering ambiguity decreases the trait's effectiveness in maintaining clarity and structured problem solving.
    %__MODULE__{
      state
      | communication_clarity: max(0.2, state.communication_clarity - 0.15),
        problem_solving_structure: max(0.2, state.problem_solving_structure - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :undergo_conflict}) do
    # Conflict situations challenge the trait's capacity for maintaining adherence to structured problem solving.
    %__MODULE__{
      state
      | problem_solving_structure: max(0.2, state.problem_solving_structure - 0.2),
        rule_adherence: max(0.2, state.rule_adherence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complete_routine_task}) do
    # Successfully completing routine tasks reinforces the trait's strength in decision making and adherence.
    %__MODULE__{
      state
      | decision_making_precision: min(1.0, state.decision_making_precision + 0.05),
        rule_adherence: min(1.0, state.rule_adherence + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ComplianceThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ComplianceThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    rule_adherence = Map.get(state, :rule_adherence, 0.8)
    communication_clarity = Map.get(state, :communication_clarity, 0.9)

    """
    Articulate compliance_thinking by prioritizing logical structure and clarity.

    Specifically:
    - Ensure communication is precise and adheres to established standards
    - Reinforce ideas with well-defined rules and guidelines
    - Approach problems with a methodical mindset to ensure consistent outcomes
    - Foster collaboration through clear, cooperative communication
    - Adapt language to express logical reasoning and structured analysis
    """
  end
end
