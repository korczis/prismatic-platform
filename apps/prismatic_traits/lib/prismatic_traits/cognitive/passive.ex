defmodule PrismaticTraits.Cognitive.Passive do
  @moduledoc """
  Passive trait implementation representing a cognitive state where the individual tends to observe and reflect rather than actively engage.

  This trait reflects a tendency toward introspection, observation, and contemplation and influences behaviors such as thoughtful listening, non-confrontational responses, and a preference for avoiding conflict when possible.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `thoughtful_listening` - Thoughtful listening (0.0 to 1.0)
  - `conflict_avoidance` - Conflict avoidance (0.0 to 1.0)
  - `introspection` - Introspection (0.0 to 1.0)
  - `reflective_thinking` - Reflective thinking (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          thoughtful_listening: float(),
          conflict_avoidance: float(),
          introspection: float(),
          reflective_thinking: float(),
          emotional_resilience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fosters a reflective response, enhancing the passive trait's influence.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Exposure to negativity prompts withdrawal, slightly reducing the trait's manifestation.
      negative: 0.9,
      # During conflict, the trait manifests as avoidance, leading to reduced engagement.
      conflict: 0.75
    },
    social_setting: %{
      # Solitude enhances introspection and reflection, strengthening the trait.
      solitary: 1.3,
      # Small groups foster controlled engagement, slightly increasing the trait's effect.
      small_group: 1.1,
      # Large crowds can overwhelm, causing a decrease in the trait's influence.
      large_crowd: 0.8,
      # Public speaking demands active engagement, reducing the passive trait.
      public_speaking: 0.7
    },
    task_nature: %{
      # Routine tasks promote reflection, reinforcing the passive trait.
      routine: 1.2,
      # Baseline
      creative: 1.0,
      # Analytical tasks require active thinking, slightly diminishing the passive trait.
      analytical: 0.9,
      # Crisis scenarios demand rapid responses, significantly reducing passive tendencies.
      crisis: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :passive,
    base_strength: 65,
    description: """
    This trait represents an individual's inclination towards reflective and observant behavior.
    It influences a tendency to listen more than speak, think before acting, and avoid confrontation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Patience,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Intuition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.Aggressiveness,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :thoughtful_listening,
      :conflict_avoidance,
      :introspection,
      :reflective_thinking,
      :emotional_resilience
    ],
    prompt_instructions: """
    Emphasize the passive trait by focusing on observation and reflection.

    Specifically:
    - Use a calm and composed tone
    - Select words that convey understanding and insight
    - Frame interactions from a patient and reflective perspective
    - Express emotions subtly, focusing on empathy
    - Approach interactions with openness and receptivity
    """,
    state: [
      thoughtful_listening: 0.8,
      conflict_avoidance: 0.85,
      introspection: 0.9,
      reflective_thinking: 0.75,
      emotional_resilience: 0.7
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Passive{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Passive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Passive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance reflective thinking and introspection.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.1),
        introspection: min(1.0, state.introspection + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts trigger avoidance behavior, reducing the influence of introspection.
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.15),
        introspection: max(0.5, state.introspection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_reflection}) do
    # Solitude promotes deeper introspection and reflective thinking.
    %__MODULE__{
      state
      | introspection: min(1.0, state.introspection + 0.2),
        reflective_thinking: min(1.0, state.reflective_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking requires active engagement, reducing passive tendencies.
    %__MODULE__{
      state
      | thoughtful_listening: max(0.6, state.thoughtful_listening - 0.2),
        conflict_avoidance: max(0.6, state.conflict_avoidance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Passive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Passive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    thoughtful_listening = Map.get(state, :thoughtful_listening, 0.8)
    introspection = Map.get(state, :introspection, 0.9)

    """
    Emphasize passive behavior by fostering an environment of calm reflection.

    Specifically:
    - Listen attentively and respond with consideration
    - Reflect deeply on your thoughts and experiences
    - Approach conversations with empathy and understanding
    - Maintain a patient demeanor, even in challenging situations
    - Prefer non-confrontational approaches to problem-solving
    """
  end
end
