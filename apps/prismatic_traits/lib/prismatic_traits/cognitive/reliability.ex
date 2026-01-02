defmodule PrismaticTraits.Cognitive.Reliability do
  @moduledoc """
  Reliability trait implementation representing a consistent and dependable cognitive pattern.

  This trait reflects a tendency toward stability and trustworthiness and influences consistent behaviors and responsible decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_completion` - Task completion (0.0 to 1.0)
  - `commitment_adherence` - Commitment adherence (0.0 to 1.0)
  - `punctuality` - Punctuality (0.0 to 1.0)
  - `decision_consistency` - Decision consistency (0.0 to 1.0)
  - `methodical_approach` - Methodical approach (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_completion: float(),
          commitment_adherence: float(),
          punctuality: float(),
          decision_consistency: float(),
          methodical_approach: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the feeling of dependability, enhancing this trait.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions challenge reliability, causing slight instability.
      negative: 0.8,
      # During conflict, reliability may be compromised, leading to less dependable outcomes.
      conflict: 0.7
    },
    task_urgency: %{
      # Reliability remains consistent under low urgency scenarios.
      low: 1.0,
      # A moderate increase as tasks require slightly more attention.
      medium: 1.1,
      # High urgency enhances focus and dependability to meet deadlines.
      high: 1.3,
      # Critical situations significantly boost the reliability trait to ensure success.
      critical: 1.4
    },
    emotional_context: %{
      # A calm environment supports the natural stability of reliability.
      calm: 1.1,
      # Tension can slightly disrupt the reliable decision-making process.
      tense: 0.9,
      # Chaos challenges the ability to maintain reliability, reducing its effectiveness.
      chaotic: 0.8,
      # A supportive context enhances reliability, promoting better outcomes.
      supportive: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :reliability,
    base_strength: 70,
    description: """
    Reliability embodies a steady, consistent approach to problem-solving and decision-making.
    It influences behaviors such as punctuality, adherence to commitments, and a methodical approach to tasks.
    Communication is often clear and direct, ensuring understanding and fostering trust.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AttentionToDetail,
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Cognitive.CommunicationClarity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :commitment_adherence,
      :punctuality,
      :decision_consistency,
      :methodical_approach
    ],
    prompt_instructions: """
    Express reliability by emphasizing consistency and trustworthiness.

    Specifically:
    - Use clear and precise language to convey messages
    - Maintain a steady tone, avoiding emotional extremes
    - Frame discussions around commitment and follow-through
    - Express emotions in a measured, controlled manner
    - Foster interactions that build trust and reliability
    """,
    state: [
      task_completion: 0.85,
      commitment_adherence: 0.9,
      punctuality: 0.8,
      decision_consistency: 0.85,
      methodical_approach: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Reliability{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Reliability.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Reliability)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces the reliability trait by boosting confidence in consistent outcomes.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.1),
        commitment_adherence: min(1.0, state.commitment_adherence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_event}) do
    # Unexpected events can challenge the stability of reliability, causing a temporary lapse.
    %__MODULE__{
      state
      | decision_consistency: max(0.5, state.decision_consistency - 0.2),
        methodical_approach: max(0.5, state.methodical_approach - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_approaching}) do
    # As deadlines approach, the reliability trait is heightened to ensure tasks are completed.
    %__MODULE__{
      state
      | punctuality: min(1.0, state.punctuality + 0.15),
        task_completion: min(1.0, state.task_completion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances all aspects of reliability, providing a stable base.
    %__MODULE__{
      state
      | commitment_adherence: min(1.0, state.commitment_adherence + 0.1),
        decision_consistency: min(1.0, state.decision_consistency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Reliability.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Reliability.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    task_completion = Map.get(state, :task_completion, 0.85)
    commitment_adherence = Map.get(state, :commitment_adherence, 0.9)

    """
    Express reliability by focusing on consistent and dependable outcomes.

    Specifically:
    - Use language that reflects a high degree of task completion and adherence to commitments
    - Maintain a balanced tone, avoiding fluctuations that might suggest unreliability
    - Frame your communication around the importance of completing tasks and fulfilling promises
    - Express emotions that reinforce trust and dependability
    - Approach interactions with a focus on building and maintaining reliability
    """
  end
end
