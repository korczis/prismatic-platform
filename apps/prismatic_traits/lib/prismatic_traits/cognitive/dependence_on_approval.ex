defmodule PrismaticTraits.Cognitive.DependenceOnApproval do
  @moduledoc """
  Dependence_on_approval trait implementation representing an individual's need for external validation and affirmation.

  This trait reflects a tendency toward seeking approval from others and influences decision-making, self-esteem, and social interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `approval_seeking` - Approval seeking (0.0 to 1.0)
  - `self_esteem_fluctuation` - Self esteem fluctuation (0.0 to 1.0)
  - `anxiety_level` - Anxiety level (0.0 to 1.0)
  - `social_sensitivity` - Social sensitivity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          approval_seeking: float(),
          self_esteem_fluctuation: float(),
          anxiety_level: float(),
          social_sensitivity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost self-esteem and reinforce approval-seeking behavior
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions diminish self-worth and increase anxiety
      negative: 0.7,
      # Conflict situations heighten stress and dependence on reassurance
      conflict: 0.6
    },
    social_setting: %{
      # Being in a group setting enhances the need to conform and seek approval
      group: 1.2,
      # Baseline
      one_on_one: 1.0,
      # Anonymity slightly reduces the need for approval
      anonymous: 0.9,
      # Presence of authority figures increases self-consciousness
      authoritative: 0.8
    },
    feedback_received: %{
      # Receiving praise strongly reinforces approval dependency
      praise: 1.4,
      # Constructive feedback is somewhat reassuring but still affects stress
      constructive: 1.1,
      # Criticism significantly lowers self-esteem and increases anxiety
      criticism: 0.6,
      # Lack of feedback creates uncertainty, mildly affecting self-worth
      no_feedback: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :dependence_on_approval,
    base_strength: 70,
    description: """
    Dependence on approval is characterized by a strong need for validation from others to maintain self-esteem and decision-making confidence.
    This trait influences how individuals perceive themselves and react in social contexts, often leading to people-pleasing behaviors and a heightened sensitivity to others' opinions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Social.Communicative,
      PrismaticTraits.Emotional.Sensitivity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Independence,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Assertiveness,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :self_esteem,
      :social_interaction,
      :emotional_responsiveness,
      :confidence_levels
    ],
    prompt_instructions: """
    Express dependence on approval with a strong focus on external validation and social harmony.

    Specifically:
    - Use a warm and agreeable tone
    - Choose words that emphasize consensus and acceptance
    - Frame statements from a collective perspective, valuing group opinion
    - Show emotional sensitivity and responsiveness to feedback
    - Approach interactions with a cooperative and accommodating manner
    """,
    state: [
      approval_seeking: 0.75,
      self_esteem_fluctuation: 0.65,
      anxiety_level: 0.55,
      social_sensitivity: 0.8
    ]

  @impl true
@doc """
Handles the receive_praise event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DependenceOnApproval{}
    iex> event = %{type: :receive_praise}
    iex> updated_state = PrismaticTraits.Cognitive.DependenceOnApproval.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DependenceOnApproval)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :receive_praise}) do

    # Receiving praise boosts approval-seeking behavior and stabilizes self-esteem.
    %__MODULE__{
      state
      | approval_seeking: min(1.0, state.approval_seeking + 0.15),
        self_esteem_fluctuation: max(0.0, state.self_esteem_fluctuation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_criticism}) do
    # Receiving criticism increases anxiety and destabilizes self-esteem.
    %__MODULE__{
      state
      | approval_seeking: min(1.0, state.approval_seeking + 0.1),
        self_esteem_fluctuation: min(1.0, state.self_esteem_fluctuation + 0.2),
        anxiety_level: min(1.0, state.anxiety_level + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_conflict}) do
    # Experiencing conflict increases anxiety and heightens social sensitivity.
    %__MODULE__{
      state
      | anxiety_level: min(1.0, state.anxiety_level + 0.2),
        social_sensitivity: min(1.0, state.social_sensitivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DependenceOnApproval.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DependenceOnApproval.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    approval_seeking = Map.get(state, :approval_seeking, 0.75)
    self_esteem_fluctuation = Map.get(state, :self_esteem_fluctuation, 0.65)
    _anxiety_level = Map.get(state, :anxiety_level, 0.55)
    _social_sensitivity = Map.get(state, :social_sensitivity, 0.8)

    """
    Express dependence on approval by emphasizing the need for external validation and support.

    Specifically:
    - Maintain a diplomatic and considerate tone
    - Use language that fosters inclusivity and seeks consensus
    - Highlight the importance of feedback in shaping self-perception
    - Display emotional sensitivity, particularly when faced with criticism
    - Prioritize harmony and mutual understanding in interactions
    """
  end
end
