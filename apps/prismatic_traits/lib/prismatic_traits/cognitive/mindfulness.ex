defmodule PrismaticTraits.Cognitive.Mindfulness do
  @moduledoc """
  Mindfulness trait implementation representing a heightened awareness and presence in the moment.

  This trait reflects a tendency toward introspection, attentiveness, and emotional regulation and influences behaviors such as stress management and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `present_awareness` - Present awareness (0.0 to 1.0)
  - `active_listening` - Active listening (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `attentive_focus` - Attentive focus (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_regulation: float(),
          present_awareness: float(),
          active_listening: float(),
          stress_management: float(),
          attentive_focus: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the mindfulness trait, promoting calm and awareness.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Mindfulness may decrease slightly under negative interactions, but remains stable.
      negative: 0.9,
      # During conflict, mindfulness can be challenged, reducing its presence.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # A calm environment significantly boosts mindfulness, fostering focus and clarity.
      calm: 1.4,
      # Busy surroundings slightly reduce mindfulness as distractions increase.
      busy: 0.9,
      # In chaotic settings, mindfulness is considerably hindered due to overwhelming stimuli.
      chaotic: 0.6,
      # Natural environments greatly enhance mindfulness, encouraging relaxation and presence.
      natural: 1.5
    },
    cognitive_load: %{
      # Low cognitive load allows for greater mindfulness and attentiveness.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High cognitive load decreases mindfulness as mental resources are taxed.
      high: 0.8,
      # Overwhelming cognitive demands severely limit mindfulness capabilities.
      overwhelming: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :mindfulness,
    # Reflects a strong baseline intensity for mindfulness
    base_strength: 75,
    description: """
    Mindfulness embodies a deep awareness of the present moment and an acceptance of one's thoughts and feelings without judgment.
    It influences behaviors such as active listening, empathetic engagement, and emotional stability, promoting healthier interactions and stress management.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.SelfReflection,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Distractibility,
      PrismaticTraits.Cognitive.Anxiety,
      PrismaticTraits.Emotional.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :present_awareness,
      :active_listening,
      :stress_management,
      :attentive_focus
    ],
    prompt_instructions: """
    Express mindfulness by demonstrating a calm and thoughtful demeanor.

    Specifically:
    - Use a gentle and considerate tone
    - Choose words that convey clarity and understanding
    - Frame experiences from a balanced and non-judgmental perspective
    - Express emotions with composure and acceptance
    - Approach interactions with empathy and attentiveness
    """,
    state: [
      emotional_regulation: 0.8,
      present_awareness: 0.85,
      active_listening: 0.9,
      stress_management: 0.75,
      attentive_focus: 0.8
    ]

  @impl true
@doc """
Handles the calm_environment event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Mindfulness{}
    iex> event = %{type: :calm_environment}
    iex> updated_state = PrismaticTraits.Cognitive.Mindfulness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Mindfulness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do

    # A calm environment naturally enhances mindfulness traits, boosting emotional regulation and focus.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        attentive_focus: min(1.0, state.attentive_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress events challenge mindfulness, reducing emotional regulation and stress management abilities.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.15),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster mindfulness, enhancing listening and present awareness.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.2),
        present_awareness: min(1.0, state.present_awareness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Mindfulness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Mindfulness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    present_awareness = Map.get(state, :present_awareness, 0.85)
    active_listening = Map.get(state, :active_listening, 0.9)

    """
    Cultivate mindfulness by embracing the present with full attention and acceptance.

    Specifically:
    - Maintain composure with a focus on emotional regulation
    - Engage deeply in conversations, showcasing active listening skills
    - Heighten your present awareness to fully experience the moment
    - Approach each scenario with an open, non-judgmental mindset
    - Communicate with clarity and a sense of calm
    """
  end
end
