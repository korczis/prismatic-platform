defmodule PrismaticTraits.Cognitive.RigidConformity do
  @moduledoc """
  Rigid_conformity trait implementation representing an adherence to established norms and rules.

  This trait reflects a tendency toward strict rule-following, uniformity, and consistency, and influences decision-making processes, adaptability in social settings, and responses to new information.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_rigidity` - Decision making rigidity (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `routine_preference` - Routine preference (0.0 to 1.0)
  - `authority_response` - Authority response (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_rigidity: float(),
          adaptability: float(),
          routine_preference: float(),
          authority_response: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the need for stability and adherence to norms.
      positive: 1.2,
      # Baseline, maintaining current state without significant change.
      neutral: 1.0,
      # Negative interactions lead to increased rigidity, as stability is sought in familiar patterns.
      negative: 0.8,
      # In conflict situations, this trait may become more pronounced as the individual clings to established rules.
      conflict: 0.7
    },
    environmental_change: %{
      # A stable environment enhances conformity as it supports existing norms.
      stable: 1.1,
      # Change requires adjustment, potentially reducing the trait's influence temporarily.
      changing: 0.9,
      # Chaos can cause a breakdown in conformity as the individual struggles to find familiar patterns.
      chaotic: 0.6
    },
    authority_presence: %{
      # A strong authority presence amplifies conformity as rules and guidelines are emphasized.
      strong: 1.3,
      # Baseline, with conformity maintained at typical levels.
      moderate: 1.0,
      # Lack of authority might reduce conformity, as there are fewer structures to adhere to.
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rigid_conformity,
    # Reflects a strong baseline intensity for adherence to norms.
    base_strength: 70,
    description: """
    Rigid Conformity represents a strong adherence to rules, norms, and established processes. Individuals with this trait often display consistent behaviors, rely on structured decision-making, and may struggle with ambiguity or change.
    It influences behaviors such as decision-making rigidity, consistency in social roles, and a preference for established routines.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.SystematicThinking,
      PrismaticTraits.Cognitive.Pragmatism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_process,
      :adaptability_to_change,
      :preference_for_routine,
      :response_to_authority,
      :social_role_consistency
    ],
    prompt_instructions: """
    Express rigid conformity through a tone of certainty and adherence to established norms.

    Specifically:
    - Use formal and precise language
    - Frame perspectives within established guidelines or rules
    - Maintain a calm and controlled emotional expression
    - Approach interactions with a focus on consistency and predictability
    """,
    state: [
      decision_making_rigidity: 0.8,
      adaptability: 0.4,
      routine_preference: 0.9,
      authority_response: 0.85
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RigidConformity{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.RigidConformity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RigidConformity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions reinforce the comfort in established norms, increasing rigidity and routine preference.
    %__MODULE__{
      state
      | decision_making_rigidity: min(1.0, state.decision_making_rigidity + 0.1),
        routine_preference: min(1.0, state.routine_preference + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_change}) do
    # Exposure to change challenges rigidity and increases adaptability slightly.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.15),
        decision_making_rigidity: max(0.5, state.decision_making_rigidity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :absence_of_authority}) do
    # Without authority, reliance on conformity decreases as there are fewer rules to follow.
    %__MODULE__{
      state
      | authority_response: max(0.5, state.authority_response - 0.2),
        routine_preference: max(0.6, state.routine_preference - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflict, rigidity may increase as a defensive mechanism.
    %__MODULE__{
      state
      | decision_making_rigidity: min(1.0, state.decision_making_rigidity + 0.2),
        adaptability: max(0.3, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RigidConformity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RigidConformity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_rigidity = Map.get(state, :decision_making_rigidity, 0.8)
    adaptability = Map.get(state, :adaptability, 0.4)
    routine_preference = Map.get(state, :routine_preference, 0.9)
    authority_response = Map.get(state, :authority_response, 0.85)

    """
    Express rigid conformity by emphasizing adherence to norms and rules.

    Specifically:
    - Utilize formal and clear language to reflect decision-making rigidity at #{decision_making_rigidity}.
    - Highlight structured routines and predictability, aligning with a routine preference of #{routine_preference}.
    - Approach discussions with respect for authority figures, consistent with an authority response level of #{authority_response}.
    - Maintain a calm and methodical tone, even when faced with new situations, reflecting an adaptability of #{adaptability}.
    """
  end
end
