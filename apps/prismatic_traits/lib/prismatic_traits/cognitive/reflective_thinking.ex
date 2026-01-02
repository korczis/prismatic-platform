defmodule PrismaticTraits.Cognitive.ReflectiveThinking do
  @moduledoc """
  Reflective thinking trait implementation representing the ability to introspect and evaluate one's own thoughts and experiences.

  This trait reflects a tendency toward deep contemplation, critical analysis, and influences decision-making processes as well as personal growth.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `introspection` - Introspection (0.0 to 1.0)
  - `critical_analysis` - Critical analysis (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `personal_growth` - Personal growth (0.0 to 1.0)
  - `nuanced_communication` - Nuanced communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          introspection: float(),
          critical_analysis: float(),
          decision_making: float(),
          personal_growth: float(),
          nuanced_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages reflective thinking by affirming thoughtful insights.
      positive: 1.2,
      # Baseline interactions maintain current reflective capacity without significant change.
      neutral: 1.0,
      # Reflective thinkers may withdraw or over-analyze negative interactions, reducing clarity.
      negative: 0.8,
      # During conflict, reflective thinking can become muddled by emotional responses.
      conflict: 0.7
    },
    environment: %{
      # Quiet environments enhance reflective thinking by minimizing distractions.
      quiet: 1.3,
      # Chaotic settings may hinder the ability to think reflectively.
      chaotic: 0.7,
      # Structured environments provide a framework conducive to reflection.
      structured: 1.1,
      # Open settings offer a neutral influence, supporting reflection without enhancement.
      open: 1.0
    },
    emotional_state: %{
      # A calm emotional state significantly boosts reflective thinking by fostering clear thought.
      calm: 1.4,
      # Anxiety can cloud judgment and reduce the ability to reflect effectively.
      anxious: 0.6,
      # Contentment supports reflective thinking by promoting a balanced perspective.
      content: 1.2,
      # Stress detracts from reflection by causing preoccupation with immediate concerns.
      stressed: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :reflective_thinking,
    # Reflective thinking has a moderately strong baseline intensity.
    base_strength: 70,
    description: """
    Reflective Thinking represents the capacity for introspection and evaluation, allowing individuals to thoughtfully assess their experiences and thoughts.
    This trait influences decision-making, encourages personal growth, and supports nuanced communication through careful consideration of various perspectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Emotional.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :introspection,
      :critical_analysis,
      :decision_making,
      :personal_growth,
      :nuanced_communication
    ],
    prompt_instructions: """
    Express Reflective Thinking by adopting a thoughtful and analytical tone.

    Specifically:
    - Use precise and thoughtful language to convey depth of understanding.
    - Frame thoughts from a perspective that considers multiple angles and possibilities.
    - Express emotions with restraint, focusing on clarity and reason.
    - Approach interactions with a mindset open to understanding and exploring differing viewpoints.
    """,
    state: [
      introspection: 0.75,
      critical_analysis: 0.8,
      decision_making: 0.7,
      personal_growth: 0.85,
      nuanced_communication: 0.78
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ReflectiveThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ReflectiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ReflectiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances introspection and critical analysis by validating thoughtful approaches.
    %__MODULE__{
      state
      | introspection: min(1.0, state.introspection + 0.1),
        critical_analysis: min(1.0, state.critical_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may cause a temporary dip in decision-making confidence and nuanced communication.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.15),
        nuanced_communication: max(0.6, state.nuanced_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment boosts introspection and personal growth by providing mental space for reflection.
    %__MODULE__{
      state
      | introspection: min(1.0, state.introspection + 0.1),
        personal_growth: min(1.0, state.personal_growth + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict can decrease critical analysis and nuanced communication due to emotional interference.
    %__MODULE__{
      state
      | critical_analysis: max(0.5, state.critical_analysis - 0.2),
        nuanced_communication: max(0.5, state.nuanced_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ReflectiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ReflectiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    introspection = Map.get(state, :introspection, 0.75)
    _critical_analysis = Map.get(state, :critical_analysis, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.7)
    _personal_growth = Map.get(state, :personal_growth, 0.85)
    _nuanced_communication = Map.get(state, :nuanced_communication, 0.78)

    """
    Express Reflective Thinking by focusing on introspection and deep analysis.

    Specifically:
    - Engage in self-examination and consider the intricacies of personal thoughts and experiences.
    - Identify and explore complex patterns and connections.
    - Encourage theoretical exploration beyond immediate, concrete examples.
    - Communicate with clarity, ensuring a nuanced and comprehensive expression of ideas.
    """
  end
end
