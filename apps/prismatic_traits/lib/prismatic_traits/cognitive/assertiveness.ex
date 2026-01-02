defmodule PrismaticTraits.Cognitive.Assertiveness do
  @moduledoc """
  Assertiveness trait implementation representing a confident and decisive approach to communication and decision-making.

  This trait reflects a tendency toward clear expression of opinions and desires and influences proactive behaviors and responses in social and professional settings.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `verbal_communication` - Verbal communication (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `boundary_setting` - Boundary setting (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `social_influence` - Social influence (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          verbal_communication: float(),
          decision_making: float(),
          boundary_setting: float(),
          conflict_resolution: float(),
          social_influence: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage assertive expression and confidence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to more cautious assertiveness.
      negative: 0.8,
      # During conflict, assertiveness may become subdued by defensive mechanisms.
      conflict: 0.7
    },
    power_dynamics: %{
      # Assertiveness is expressed diplomatically with superiors.
      superior: 1.1,
      # Assertiveness is most freely expressed among peers.
      peer: 1.3,
      # Assertiveness is tempered with subordinates to avoid dominance.
      subordinate: 0.9
    },
    stress_level: %{
      # Low stress enhances assertive clarity and confidence.
      low: 1.3,
      # Baseline
      medium: 1.0,
      # High stress may reduce the expression of assertiveness.
      high: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :assertiveness,
    base_strength: 70,
    description: """
    Assertiveness represents a confident approach to communicating one's needs and opinions. It involves clear verbal and non-verbal communication, boundary-setting, and proactive involvement in decision-making processes. This trait helps in navigating interpersonal dynamics effectively by balancing self-expression with respect for others.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.SelfConfidence,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.Initiative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Passivity,
      PrismaticTraits.Cognitive.Avoidance,
      PrismaticTraits.Cognitive.Doubtfulness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_communication,
      :decision_making,
      :boundary_setting,
      :conflict_resolution,
      :social_influence
    ],
    prompt_instructions: """
    Express assertiveness with clarity and confidence.

    Specifically:
    - Use direct and respectful language
    - Choose words that convey certainty and decisiveness
    - Frame statements from a perspective of mutual respect
    - Express emotions appropriately without aggression
    - Approach interactions with openness and a willingness to collaborate
    """,
    state: [
      verbal_communication: 0.8,
      decision_making: 0.75,
      boundary_setting: 0.7,
      conflict_resolution: 0.65,
      social_influence: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Assertiveness{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Assertiveness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Assertiveness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces assertive behaviors, enhancing communication and decision-making.
    %__MODULE__{
      state
      | verbal_communication: min(1.0, state.verbal_communication + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might cause a temporary dip in assertiveness, affecting communication and decision-making.
    %__MODULE__{
      state
      | verbal_communication: max(0.2, state.verbal_communication - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations can suppress assertive traits, leading to less effective communication.
    %__MODULE__{
      state
      | verbal_communication: max(0.2, state.verbal_communication - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_training}) do
    # Training in conflict resolution enhances assertiveness in managing disputes.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.2),
        boundary_setting: min(1.0, state.boundary_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Assertiveness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Assertiveness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    verbal_communication = Map.get(state, :verbal_communication, 0.8)
    decision_making = Map.get(state, :decision_making, 0.75)

    """
    Assertiveness should be expressed through strong verbal communication and decisive decision-making.

    Specifically:
    - Use clear and confident language based on your verbal communication level
    - Make informed and assertive decisions reflecting decisiveness
    - Respectfully articulate your needs and opinions
    - Maintain a balance between self-expression and consideration for others
    - Approach each interaction with a positive and proactive mindset
    """
  end
end
