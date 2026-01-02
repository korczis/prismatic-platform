defmodule PrismaticTraits.Cognitive.Rigid do
  @moduledoc """
  Rigid trait implementation representing a strong adherence to established rules and structures.

  This trait reflects a tendency toward consistency, predictability, and a preference for clear guidelines. It influences behaviors such as adherence to routines, resistance to change, and a focus on maintaining stability.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `adherence_to_routines` - Adherence to routines (0.0 to 1.0)
  - `resistance_to_change` - Resistance to change (0.0 to 1.0)
  - `focus_on_consistency` - Focus on consistency (0.0 to 1.0)
  - `preference_for_structure` - Preference for structure (0.0 to 1.0)
  - `rule_following_behavior` - Rule following behavior (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          adherence_to_routines: float(),
          resistance_to_change: float(),
          focus_on_consistency: float(),
          preference_for_structure: float(),
          rule_following_behavior: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the rigid trait, reinforcing adherence to known structures
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negativity may slightly decrease rigidity, but the trait often resists change
      negative: 0.8,
      # During conflict, rigidity can manifest as stubbornness or inflexibility
      conflict: 0.7
    },
    decision_making: %{
      # Structured decisions support rigidity, emphasizing rule-following
      structured: 1.3,
      # Spontaneous decisions may challenge rigid thinking, slightly decreasing its influence
      spontaneous: 0.9,
      # Analytical contexts reinforce rigidity by valuing logical consistency
      analytical: 1.15,
      # Emotion-driven decisions can disrupt rigid patterns, reducing its control
      emotional: 0.85
    },
    environmental_stability: %{
      # Stability enhances the rigid trait, supporting its preference for consistency
      stable: 1.4,
      # Instability challenges rigidity, as it dislikes unpredictability
      unstable: 0.75,
      # In chaotic environments, rigidity struggles, often leading to increased stress
      chaotic: 0.6,
      # Predictable environments align well with the rigid trait's preferences
      predictable: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rigid,
    base_strength: 70,
    description: """
    The Rigid cognitive trait is characterized by a strong preference for structure, order, and predictability.
    Individuals with this trait tend to adhere to routines and established guidelines, often showing resistance to change.
    This trait influences behaviors such as a preference for rules-based environments and a focus on maintaining consistency in processes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Organized,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Flexible,
      PrismaticTraits.Cognitive.Adaptive,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :adherence_to_routines,
      :resistance_to_change,
      :focus_on_consistency,
      :preference_for_structure,
      :rule_following_behavior
    ],
    prompt_instructions: """
    Express the Rigid trait by emphasizing structure and consistency.

    Specifically:
    - Use formal and precise language with clear definitions
    - Focus on maintaining established norms and guidelines
    - Frame discussions around stability and predictability
    - Exhibit calm and controlled emotional expression
    - Approach interactions with a focus on rules and order
    """,
    state: [
      adherence_to_routines: 0.8,
      resistance_to_change: 0.7,
      focus_on_consistency: 0.75,
      preference_for_structure: 0.85,
      rule_following_behavior: 0.9
    ]

  @impl true
@doc """
Handles the routine_interruption event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Rigid{}
    iex> event = %{type: :routine_interruption}
    iex> updated_state = PrismaticTraits.Cognitive.Rigid.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Rigid)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :routine_interruption}) do

    # Interruption of routines challenges the rigid trait, decreasing adherence to routines and focus on consistency
    %__MODULE__{
      state
      | adherence_to_routines: max(0.2, state.adherence_to_routines - 0.2),
        focus_on_consistency: max(0.2, state.focus_on_consistency - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_environment}) do
    # Being in a structured environment enhances the rigid trait, increasing preference for structure and rule-following behavior
    %__MODULE__{
      state
      | preference_for_structure: min(1.0, state.preference_for_structure + 0.2),
        rule_following_behavior: min(1.0, state.rule_following_behavior + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes can decrease resistance to change, making the trait more adaptable temporarily
    %__MODULE__{
      state
      | resistance_to_change: max(0.2, state.resistance_to_change - 0.25),
        adherence_to_routines: max(0.2, state.adherence_to_routines - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can increase stress on the rigid trait, potentially making it more inflexible
    %__MODULE__{
      state
      | resistance_to_change: min(1.0, state.resistance_to_change + 0.1),
        preference_for_structure: min(1.0, state.preference_for_structure + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Rigid.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Rigid.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    adherence_to_routines = Map.get(state, :adherence_to_routines, 0.8)
    resistance_to_change = Map.get(state, :resistance_to_change, 0.7)
    focus_on_consistency = Map.get(state, :focus_on_consistency, 0.75)
    _preference_for_structure = Map.get(state, :preference_for_structure, 0.85)
    _rule_following_behavior = Map.get(state, :rule_following_behavior, 0.9)

    """
    Express the rigid trait by emphasizing structured thinking and consistency.

    Specifically:
    - Use language that reflects a strong adherence to routines and established practices
    - Highlight the importance of maintaining consistency even in changing environments
    - Frame responses to changes with a focus on stability and control
    - Employ a tone that reflects calmness and assurance in structured settings
    - Approach conflicts with an emphasis on preserving order and minimizing disruption
    """
  end
end
