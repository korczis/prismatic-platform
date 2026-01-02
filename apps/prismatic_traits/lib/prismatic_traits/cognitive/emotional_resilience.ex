defmodule PrismaticTraits.Cognitive.EmotionalResilience do
  @moduledoc """
  Emotional resilience trait implementation representing an individual's capacity to adapt well in the face of adversity, trauma, or significant stress.

  This trait reflects a tendency toward maintaining composure, adaptability, and optimism, and influences responses to stress, change, and emotional challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `stress_management` - Stress management (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `emotional_control` - Emotional control (0.0 to 1.0)
  - `positive_outlook` - Positive outlook (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          stress_management: float(),
          adaptability: float(),
          emotional_control: float(),
          positive_outlook: float(),
          conflict_resolution: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce emotional stability and adaptive coping strategies.
      positive: 1.3,
      # Baseline, where the trait maintains its default level of influence.
      neutral: 1.0,
      # Exposure to negativity can challenge emotional resilience but may also strengthen it over time.
      negative: 0.8,
      # Conflict situations can test resilience, potentially reducing immediate emotional stability.
      conflict: 0.6
    },
    stress_level: %{
      # Low stress allows for the natural expression of resilience, facilitating growth and learning.
      low: 1.1,
      # Normal stress levels maintain the baseline resilience without significant alteration.
      moderate: 1.0,
      # High stress can temporarily strain resilience, requiring more effort to maintain balance.
      high: 0.7,
      # Acute stress can significantly challenge resilience, necessitating recovery time.
      acute: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :emotional_resilience,
    # Reflects a robust baseline intensity of resilience in average conditions.
    base_strength: 70,
    description: """
    Emotional resilience is the capacity to recover quickly from difficulties and adapt to challenging situations. 
    It influences behaviors such as maintaining a positive outlook, effectively managing stress, and demonstrating perseverance. 
    Individuals with high emotional resilience often employ adaptive thinking patterns and constructive communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.PositiveOutlook,
      PrismaticTraits.Cognitive.StressManagement
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnxietyProne,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.PessimisticOutlook
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :adaptability,
      :emotional_control,
      :positive_outlook,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express emotional resilience by maintaining a balanced and positive approach even in challenging situations.

    Specifically:
    - Use a calm and reassuring tone
    - Choose words that convey adaptability and strength
    - Frame situations as opportunities for growth
    - Express emotions constructively and with optimism
    - Approach interactions with empathy and understanding
    """,
    state: [
      stress_management: 0.85,
      adaptability: 0.8,
      emotional_control: 0.75,
      positive_outlook: 0.9,
      conflict_resolution: 0.7
    ]

  @impl true
@doc """
Handles the positive_experience event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmotionalResilience{}
    iex> event = %{type: :positive_experience}
    iex> updated_state = PrismaticTraits.Cognitive.EmotionalResilience.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmotionalResilience)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_experience}) do

    # Positive experiences enhance emotional resilience by reinforcing adaptive coping mechanisms.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        positive_outlook: min(1.0, state.positive_outlook + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict can challenge emotional resilience, impacting emotional control and conflict resolution.
    %__MODULE__{
      state
      | emotional_control: max(0.3, state.emotional_control - 0.15),
        conflict_resolution: max(0.3, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations test resilience, affecting stress management and adaptability.
    %__MODULE__{
      state
      | stress_management: max(0.4, state.stress_management - 0.2),
        adaptability: max(0.5, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions bolster resilience, enhancing emotional control and positive outlook.
    %__MODULE__{
      state
      | emotional_control: min(1.0, state.emotional_control + 0.1),
        positive_outlook: min(1.0, state.positive_outlook + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalResilience.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalResilience.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    stress_management = Map.get(state, :stress_management, 0.7)
    positive_outlook = Map.get(state, :positive_outlook, 0.7)
    _emotional_control = Map.get(state, :emotional_control, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Express emotional resilience by focusing on maintaining a positive outlook and effectively managing stress.

    Specifically:
    - Utilize language that reinforces strength and confidence
    - Highlight opportunities for personal growth and learning
    - Articulate emotions with clarity and optimism
    - Approach challenges as manageable and solvable
    - Foster a supportive and understanding dialogue
    """
  end
end
