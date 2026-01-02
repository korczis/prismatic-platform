defmodule PrismaticTraits.Cognitive.PassiveUnderstanding do
  @moduledoc """
  Passive_understanding trait implementation representing a cognitive approach characterized by receptiveness and a non-interfering observation style.

  This trait reflects a tendency toward quiet absorption of information and influences behaviors such as deep listening and reflective thinking. It allows individuals to process information without immediate judgment or response.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `reflective_thinking` - Reflective thinking (0.0 to 1.0)
  - `active_listening` - Active listening (0.0 to 1.0)
  - `information_absorption` - Information absorption (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `contextual_awareness` - Contextual awareness (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          reflective_thinking: float(),
          active_listening: float(),
          information_absorption: float(),
          emotional_resilience: float(),
          contextual_awareness: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, individuals with this trait absorb and internalize information more effectively.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, the trait's capacity to process information may be slightly hindered due to emotional interference.
      negative: 0.8,
      # During conflict, the trait may manifest as withdrawal or increased internal processing to avoid confrontation.
      conflict: 0.7
    },
    environment: %{
      # A calm environment enhances the trait's ability to process and understand information passively.
      calm: 1.3,
      # A busy environment might slightly reduce the effectiveness of passive understanding.
      busy: 0.9,
      # In a threatening environment, the trait's effectiveness is significantly diminished as self-preservation takes precedence.
      threatening: 0.6,
      # A supportive environment greatly enhances the trait's natural tendencies, fostering deeper understanding.
      supportive: 1.4
    },
    task_type: %{
      # Analytical tasks suit this trait as they allow for quiet contemplation and understanding.
      analytical: 1.1,
      # Baseline
      creative: 1.0,
      # Routine tasks might not fully engage the trait, slightly lowering its effectiveness.
      routine: 0.9,
      # Urgent tasks can disrupt the passive nature of this trait, requiring quicker responses.
      urgent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :passive_understanding,
    base_strength: 65,
    description: """
    Passive Understanding represents a cognitive style that favors deep processing and reflective thought over immediate response.
    This trait influences behaviors such as active listening, thoughtful reflection, and a preference for absorbing information before forming opinions.
    It is characterized by a quiet, observant nature that values understanding over immediate action.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.DeepFocus,
      PrismaticTraits.Cognitive.EmpatheticListening
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ImpulsiveAction,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.AssertiveCommunication
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :reflective_thinking,
      :active_listening,
      :information_absorption,
      :emotional_resilience,
      :contextual_awareness
    ],
    prompt_instructions: """
    Express passive understanding through a thoughtful and contemplative tone.

    Specifically:
    - Use language that conveys patience and receptiveness.
    - Choose words that suggest open-mindedness and curiosity.
    - Frame discussions from an observational perspective rather than a judgmental one.
    - Express emotions subtly, focusing on empathy and understanding.
    - Approach interactions with a non-confrontational, inclusive style.
    """,
    state: [
      reflective_thinking: 0.8,
      active_listening: 0.85,
      information_absorption: 0.9,
      emotional_resilience: 0.7,
      contextual_awareness: 0.75
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.PassiveUnderstanding{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.PassiveUnderstanding.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.PassiveUnderstanding)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance the trait's capacity for reflective thinking and information absorption.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.1),
        information_absorption: min(1.0, state.information_absorption + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations decrease the trait's effectiveness in active listening and emotional resilience.
    %__MODULE__{
      state
      | active_listening: max(0.2, state.active_listening - 0.2),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment boosts the reflective thinking and contextual awareness aspects of this trait.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.2),
        contextual_awareness: min(1.0, state.contextual_awareness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_task}) do
    # Urgent tasks can reduce the trait's natural tendency towards information absorption.
    %__MODULE__{
      state
      | information_absorption: max(0.3, state.information_absorption - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.PassiveUnderstanding.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.PassiveUnderstanding.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    reflective_thinking = Map.get(state, :reflective_thinking, 0.8)
    active_listening = Map.get(state, :active_listening, 0.85)
    information_absorption = Map.get(state, :information_absorption, 0.9)

    """
    To express passive understanding, focus on creating a thoughtful and introspective dialogue.

    Specifically:
    - Reflective thinking is key; allow ideas to percolate and mature before responding.
    - Active listening should be prioritized, where understanding others takes precedence over speaking.
    - Information absorption means taking time to fully process new information before forming conclusions.
    - Use language that is calm, supportive, and encouraging deeper thought.
    """
  end
end
