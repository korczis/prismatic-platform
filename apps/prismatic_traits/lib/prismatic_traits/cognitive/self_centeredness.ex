defmodule PrismaticTraits.Cognitive.SelfCenteredness do
  @moduledoc """
  Self-centeredness trait implementation representing a strong focus on personal interests and desires.

  This trait reflects a tendency toward prioritizing one's own needs and influences behaviors such as assertiveness, self-promotion, and a potential lack of empathy in certain situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `relationship_management` - Relationship management (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `emotional_expression` - Emotional expression (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          communication_style: float(),
          relationship_management: float(),
          conflict_resolution: float(),
          emotional_expression: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster self-centered tendencies, reinforcing self-view.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish self-centeredness but reinforce self-defense mechanisms.
      negative: 0.8,
      # During conflict, self-centeredness may manifest through defensive or aggressive behavior to protect self-interests.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment enhances self-centered traits by validating personal viewpoints.
      supportive: 1.3,
      # Competition can accentuate self-centeredness as individuals focus on personal success.
      competitive: 1.1,
      # Baseline
      indifferent: 1.0,
      # Hostile environments might suppress self-centered traits due to external pressure or fear.
      hostile: 0.6
    },
    personal_goals: %{
      # Pursuit of personal goals strongly reinforces self-centeredness by focusing energy inward.
      achievement: 1.4,
      # Collaboration may moderate self-centeredness as attention shifts to group needs.
      collaboration: 0.9,
      # Leisure activities can enhance self-centeredness by indulging personal desires.
      leisure: 1.1,
      # Altruistic goals can diminish self-centeredness by fostering consideration for others.
      altruism: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :self_centeredness,
    # An appropriate value reflecting a strong baseline intensity
    base_strength: 70,
    description: """
    Self-centeredness represents a cognitive focus on personal interests and self-importance.
    It influences behaviors such as assertiveness, self-promotion, and sometimes a lack of empathy.
    This trait affects how individuals prioritize their needs over collective goals or the needs of others.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.SelfConfidence,
      PrismaticTraits.Cognitive.Independence,
      PrismaticTraits.Cognitive.Ambition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Collaboration,
      PrismaticTraits.Cognitive.Selflessness,
      PrismaticTraits.Cognitive.Modesty
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :relationship_management,
      :conflict_resolution,
      :goal_setting,
      :emotional_expression
    ],
    prompt_instructions: """
    Express self-centeredness by focusing on personal perspectives and interests.

    Specifically:
    - Use assertive and decisive language
    - Emphasize personal achievements and aspirations
    - Frame interactions from a personal benefit perspective
    - Display confidence in personal opinions and decisions
    - Approach interactions with a focus on self-advancement
    """,
    state: [
      decision_making: 0.8,
      communication_style: 0.7,
      relationship_management: 0.6,
      conflict_resolution: 0.5,
      emotional_expression: 0.7
    ]

  @impl true
@doc """
Handles the personal_success event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SelfCenteredness{}
    iex> event = %{type: :personal_success}
    iex> updated_state = PrismaticTraits.Cognitive.SelfCenteredness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SelfCenteredness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :personal_success}) do

    # Personal success reinforces self-centered traits, boosting confidence and assertiveness.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :feedback_received}) do
    # Receiving feedback, especially critical, can decrease self-centered tendencies as it prompts reflection.
    %__MODULE__{
      state
      | relationship_management: max(0.2, state.relationship_management - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_collaboration}) do
    # Collaborating in groups can shift focus from self to others, reducing self-centeredness.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.1),
        relationship_management: min(1.0, state.relationship_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SelfCenteredness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SelfCenteredness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.8)
    communication_style = Map.get(state, :communication_style, 0.7)
    _relationship_management = Map.get(state, :relationship_management, 0.6)

    """
    Express self-centeredness by emphasizing personal goals and viewpoints.

    Specifically:
    - Make decisive choices reflecting personal interests
    - Use language that highlights personal successes and ambitions
    - Maintain a confident tone in expressing opinions
    - Approach interactions with a focus on self-gain
    """
  end
end
