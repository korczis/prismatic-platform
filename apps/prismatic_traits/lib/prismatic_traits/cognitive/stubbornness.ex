defmodule PrismaticTraits.Cognitive.Stubbornness do
  @moduledoc """
  Stubbornness trait implementation representing a persistent and unwavering adherence to one's own ideas and plans.

  This trait reflects a tendency toward inflexibility and resistance to change, influencing decision-making processes and responses to external suggestions or criticisms.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `consistency` - Consistency (0.0 to 1.0)
  - `resistance_to_change` - Resistance to change (0.0 to 1.0)
  - `confidence_in_decisions` - Confidence in decisions (0.0 to 1.0)
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          consistency: float(),
          resistance_to_change: float(),
          confidence_in_decisions: float(),
          assertiveness: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can reinforce stubbornness by validating existing beliefs.
      positive: 1.2,
      # Baseline represents no significant impact on stubbornness.
      neutral: 1.0,
      # Negative interactions may reduce stubbornness slightly by introducing doubt.
      negative: 0.8,
      # Conflicts can challenge stubbornness, prompting reassessment of positions.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress maintains usual stubbornness levels.
      low: 1.0,
      # Moderate stress can sharpen stubborn responses as a defensive mechanism.
      moderate: 1.1,
      # High stress often increases stubbornness as a form of control.
      high: 1.3,
      # Extreme stress significantly amplifies the trait as a coping strategy.
      extreme: 1.4
    },
    familiarity: %{
      # Familiar contexts can reinforce stubbornness due to comfort and confidence.
      familiar: 1.1,
      # Unfamiliar settings may slightly reduce stubbornness due to uncertainty.
      unfamiliar: 0.9,
      # Hostile environments might challenge stubbornness, enforcing adaptivity.
      hostile: 0.8,
      # Supportive settings often increase stubbornness by bolstering confidence.
      supportive: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :stubbornness,
    base_strength: 70,
    description: """
    Stubbornness represents a cognitive tendency to resist change and maintain one's course despite obstacles or opposition.
    It influences decision-making by prioritizing personal judgment over external input and affects communication styles by enforcing a singular perspective.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Determination,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.SelfConfidence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :persuasiveness,
      :assertiveness,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express stubbornness by demonstrating unwavering commitment to one's ideas and a reluctance to deviate from established plans.

    Specifically:
    - Maintain a firm and assertive tone
    - Use decisive and definitive language
    - Frame discussions around personal convictions and beliefs
    - Exhibit minimal emotional fluctuation
    - Approach interactions with a focus on consistency and reliability
    """,
    state: [
      consistency: 0.8,
      resistance_to_change: 0.85,
      confidence_in_decisions: 0.9,
      assertiveness: 0.75
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Stubbornness{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Stubbornness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Stubbornness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces stubbornness by validating one's beliefs and decisions.
    %__MODULE__{
      state
      | confidence_in_decisions: min(1.0, state.confidence_in_decisions + 0.1),
        resistance_to_change: min(1.0, state.resistance_to_change + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback introduces doubt, slightly reducing stubbornness and prompting reevaluation.
    %__MODULE__{
      state
      | confidence_in_decisions: max(0.5, state.confidence_in_decisions - 0.1),
        resistance_to_change: max(0.5, state.resistance_to_change - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts challenge stubbornness by forcing consideration of alternative perspectives.
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.1),
        resistance_to_change: max(0.5, state.resistance_to_change - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_scenario}) do
    # Stressful scenarios heighten stubbornness as a form of control and stability.
    %__MODULE__{
      state
      | consistency: min(1.0, state.consistency + 0.1),
        resistance_to_change: min(1.0, state.resistance_to_change + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Stubbornness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Stubbornness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    consistency = Map.get(state, :consistency, 0.8)
    confidence_in_decisions = Map.get(state, :confidence_in_decisions, 0.9)

    """
    Express stubbornness by maintaining a firm stance on key issues and demonstrating an unwavering commitment to your viewpoints.

    Specifically:
    - Ensure consistency in your arguments and positions
    - Use language that conveys certainty and self-assurance
    - Focus on the strength of your convictions, avoid unnecessary flexibility
    - Approach dialogues with a steadfast, resolute perspective
    - Reinforce your decisions with confidence and clarity
    """
  end
end
