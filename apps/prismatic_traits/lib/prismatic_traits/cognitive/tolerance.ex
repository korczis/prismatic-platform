defmodule PrismaticTraits.Cognitive.Tolerance do
  @moduledoc """
  Tolerance trait implementation representing the capacity to accept and respect differing opinions, behaviors, and beliefs.

  This trait reflects a tendency toward openness and understanding, influencing behaviors that promote inclusive thinking and conflict resolution.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `empathetic_listening` - Empathetic listening (0.0 to 1.0)
  - `inclusive_dialogue` - Inclusive dialogue (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `cultural_understanding` - Cultural understanding (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          conflict_resolution: float(),
          empathetic_listening: float(),
          inclusive_dialogue: float(),
          adaptability: float(),
          cultural_understanding: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the capacity for dialogue and understanding.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may challenge the trait's stability but invite growth.
      negative: 0.7,
      # During conflict, this trait may struggle but strives to maintain harmony.
      conflict: 0.5
    },
    cultural_diversity: %{
      # High cultural diversity enhances the trait by offering varied perspectives.
      high: 1.4,
      # Moderate diversity provides some opportunities for tolerance development.
      moderate: 1.1,
      # Low diversity may limit exposure to diverse views, slightly reducing tolerance.
      low: 0.9
    },
    stress_level: %{
      # Low stress allows for more patience and open-mindedness.
      low: 1.2,
      # Medium stress maintains a balanced state of tolerance.
      medium: 1.0,
      # High stress can reduce tolerance due to increased emotional strain.
      high: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :tolerance,
    base_strength: 70,
    description: """
    Tolerance is the cognitive ability to acknowledge and appreciate diverse perspectives and experiences.
    It influences behaviors such as inclusive dialogue, empathetic listening, and adaptable communication styles.
    It fosters environments where differences are celebrated and conflicts are resolved constructively.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Intolerance,
      PrismaticTraits.Cognitive.CloseMindedness,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :empathetic_listening,
      :inclusive_dialogue,
      :adaptability,
      :cultural_understanding,
      :open_communication
    ],
    prompt_instructions: """
    Express tolerance with a focus on understanding and appreciating diversity.

    Specifically:
    - Use a calm and empathetic tone to convey openness
    - Choose inclusive language that respects various viewpoints
    - Frame discussions with a focus on common ground and mutual respect
    - Express emotions in a balanced way, maintaining composure
    - Approach interactions with a willingness to learn and adapt
    """,
    state: [
      conflict_resolution: 0.75,
      empathetic_listening: 0.8,
      inclusive_dialogue: 0.7,
      adaptability: 0.85,
      cultural_understanding: 0.9
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Tolerance{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Tolerance.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Tolerance)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions increase the capacity for empathy and adaptability.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        empathetic_listening: min(1.0, state.empathetic_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cultural_exposure}) do
    # Exposure to different cultures enhances cultural understanding and inclusive dialogue.
    %__MODULE__{
      state
      | cultural_understanding: min(1.0, state.cultural_understanding + 0.15),
        inclusive_dialogue: min(1.0, state.inclusive_dialogue + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress levels can reduce empathetic listening and adaptability.
    %__MODULE__{
      state
      | empathetic_listening: max(0.2, state.empathetic_listening - 0.2),
        adaptability: max(0.2, state.adaptability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios challenge tolerance but can improve conflict resolution skills over time.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.1),
        inclusive_dialogue: max(0.2, state.inclusive_dialogue - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Tolerance.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Tolerance.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    empathetic_listening = Map.get(state, :empathetic_listening, 0.8)

    """
    Express tolerance by focusing on understanding and bridging differences.

    Specifically:
    - Enhance discussions with a calm and respectful tone
    - Use language that promotes empathy and open dialogue
    - Highlight commonalities while respecting differences
    - Maintain emotional balance, especially in challenging situations
    - Engage with a mindset open to growth and adaptation
    """
  end
end
