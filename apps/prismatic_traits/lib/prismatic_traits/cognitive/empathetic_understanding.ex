defmodule PrismaticTraits.Cognitive.EmpatheticUnderstanding do
  @moduledoc """
  Empathetic understanding trait implementation representing the ability to perceive and relate to the emotional states and perspectives of others.

  This trait reflects a tendency toward deep emotional resonance and influences behaviors such as compassionate listening and conflict resolution.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_resonance` - Emotional resonance (0.0 to 1.0)
  - `compassionate_response` - Compassionate response (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `interpersonal_connection` - Interpersonal connection (0.0 to 1.0)
  - `active_listening` - Active listening (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_resonance: float(),
          compassionate_response: float(),
          conflict_resolution: float(),
          interpersonal_connection: float(),
          active_listening: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, empathetic understanding is heightened, leading to more profound connections.
      positive: 1.3,
      # Baseline; empathy is stable without external emotional cues.
      neutral: 1.0,
      # In negative interactions, this trait strives to maintain understanding but may be challenged.
      negative: 0.9,
      # During conflicts, empathetic understanding seeks resolution but might be strained.
      conflict: 0.7
    },
    social_setting: %{
      # Intimate settings enhance the expression of empathetic understanding.
      intimate: 1.4,
      # Empathy is shared across group dynamics but slightly diluted compared to one-on-one.
      group: 1.1,
      # Public settings may limit personal connection, slightly reducing empathy.
      public: 0.9,
      # Isolation decreases the expression of empathetic understanding due to lack of interaction.
      isolated: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :empathetic_understanding,
    base_strength: 70,
    description: """
    Empathetic understanding is the cognitive ability to sense and comprehend the feelings and perspectives of others.
    It influences behaviors such as active listening, emotional support, and intuitive conflict resolution, fostering harmonious relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ActiveListening,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Social.CollaborativeSpirit,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LogicalDetachment,
      PrismaticTraits.Cognitive.CriticalJudgment,
      PrismaticTraits.Cognitive.SelfCenteredness,
      PrismaticTraits.Cognitive.AnalyticalCynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :compassionate_response,
      :conflict_resolution,
      :interpersonal_connection,
      :active_listening
    ],
    prompt_instructions: """
    When expressing empathetic understanding, aim for a warm, inclusive tone.

    Specifically:
    - Use language that is compassionate and supportive
    - Frame discussions from a perspective of mutual understanding
    - Express emotions with authenticity and sincerity
    - Approach interactions with an open heart and mind
    """,
    state: [
      emotional_resonance: 0.85,
      compassionate_response: 0.78,
      conflict_resolution: 0.80,
      interpersonal_connection: 0.82,
      active_listening: 0.88
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmpatheticUnderstanding{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.EmpatheticUnderstanding.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmpatheticUnderstanding)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions boost the ability to connect and resonate with others emotionally.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        interpersonal_connection: min(1.0, state.interpersonal_connection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge empathetic understanding, requiring more effort to maintain.
    %__MODULE__{
      state
      | compassionate_response: max(0.5, state.compassionate_response - 0.15),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :isolated_context}) do
    # Isolation decreases opportunities for empathetic engagement, reducing its expression.
    %__MODULE__{
      state
      | emotional_resonance: max(0.6, state.emotional_resonance - 0.2),
        active_listening: max(0.6, state.active_listening - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_interaction}) do
    # Group interactions enhance shared understanding but require effort to maintain individual connections.
    %__MODULE__{
      state
      | interpersonal_connection: min(1.0, state.interpersonal_connection + 0.05),
        active_listening: min(1.0, state.active_listening + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmpatheticUnderstanding.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmpatheticUnderstanding.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_resonance = Map.get(state, :emotional_resonance, 0.85)
    active_listening = Map.get(state, :active_listening, 0.88)

    """
    Express empathetic understanding by ensuring your communication is deeply connected and resonant.

    Specifically:
    - Maintain a tone that is reflective of authenticity and genuine care
    - Use language that encourages collaboration and mutual respect
    - Frame conversations in a way that highlights shared goals and perspectives
    - Emphasize emotional resonance by validating others' feelings and experiences
    - Engage in active listening, ensuring that all voices are heard and acknowledged
    """
  end
end
