defmodule PrismaticTraits.Cognitive.Empathetic do
  @moduledoc """
  Empathetic trait implementation representing a deep sensitivity to the emotions and perspectives of others.

  This trait reflects a tendency toward understanding and sharing the feelings of others and influences interpersonal communication and conflict resolution.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_resonance` - Emotional resonance (0.0 to 1.0)
  - `active_listening` - Active listening (0.0 to 1.0)
  - `interpersonal_sensitivity` - Interpersonal sensitivity (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `empathic_communication` - Empathic communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_resonance: float(),
          active_listening: float(),
          interpersonal_sensitivity: float(),
          conflict_resolution: float(),
          empathic_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the empathetic trait enhances emotional connection and understanding.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative interactions, empathy may be challenged, leading to emotional drain.
      negative: 0.8,
      # During conflict, empathy may lead to heightened tension but also a drive to resolve issues.
      conflict: 0.6
    },
    emotional_intensity: %{
      # Baseline
      low: 1.0,
      # With moderate emotional intensity, empathy aids in nuanced understanding.
      moderate: 1.1,
      # High emotional intensity may overwhelm empathy, leading to potential emotional fatigue.
      high: 0.7
    },
    familiarity_level: %{
      # Empathy is slightly reduced with strangers due to lack of personal connection.
      strangers: 0.9,
      # Baseline
      acquaintances: 1.0,
      # Empathy is heightened with friends due to established trust and understanding.
      friends: 1.2,
      # With family, empathy often reaches its peak, driven by deep personal bonds.
      family: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :empathetic,
    base_strength: 75,
    description: """
    The empathetic trait embodies a profound ability to sense, understand, and resonate with others' emotions.
    It influences behaviors such as active listening, emotional support, and nuanced communication.
    Those with strong empathetic traits often excel in roles requiring emotional intelligence and interpersonal sensitivity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DetachedAnalysis,
      PrismaticTraits.Cognitive.RationalDetachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :active_listening,
      :interpersonal_sensitivity,
      :conflict_resolution,
      :empathic_communication
    ],
    prompt_instructions: """
    Express the empathetic trait by prioritizing emotional resonance and interpersonal connection.

    Specifically:
    - Use compassionate and understanding language
    - Choose words that convey warmth and empathy
    - Frame perspectives with consideration for emotional contexts
    - Express emotions with sincerity and openness
    - Approach interactions with a genuine desire to understand and support others
    """,
    state: [
      emotional_resonance: 0.8,
      active_listening: 0.85,
      interpersonal_sensitivity: 0.9,
      conflict_resolution: 0.75,
      empathic_communication: 0.8
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Empathetic{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Empathetic.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Empathetic)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance empathetic engagement, boosting emotional resonance and active listening.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can challenge empathy, reducing emotional resonance and interpersonal sensitivity.
    %__MODULE__{
      state
      | emotional_resonance: max(0.2, state.emotional_resonance - 0.2),
        interpersonal_sensitivity: max(0.2, state.interpersonal_sensitivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts may test empathy, potentially reducing empathic communication but increasing conflict resolution efforts.
    %__MODULE__{
      state
      | empathic_communication: max(0.2, state.empathic_communication - 0.15),
        conflict_resolution: min(1.0, state.conflict_resolution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_emotional_intensity}) do
    # High emotional intensity can overwhelm empathy, decreasing emotional resonance but possibly increasing active listening to cope.
    %__MODULE__{
      state
      | emotional_resonance: max(0.2, state.emotional_resonance - 0.15),
        active_listening: min(1.0, state.active_listening + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Empathetic.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Empathetic.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    active_listening = Map.get(state, :active_listening, 0.85)

    """
    Express empathetic by focusing on emotional connection and understanding.

    Specifically:
    - Emphasize the importance of emotional resonance with a focus on shared feelings
    - Highlight active listening by giving full attention and validating others' experiences
    - Use empathetic language that reflects warmth and compassion
    - Approach interactions with patience and a willingness to understand deeper emotions
    - When emotions are high, prioritize calming and supportive communication
    """
  end
end
