defmodule PrismaticTraits.Cognitive.Humility do
  @moduledoc """
  Humility trait implementation representing a balanced and modest self-perception.

  This trait reflects a tendency toward acknowledging personal limitations and influences behaviors such as openness to feedback, collaboration, and adaptive learning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `open_mindedness` - Open mindedness (0.0 to 1.0)
  - `collaborative_communication` - Collaborative communication (0.0 to 1.0)
  - `adaptive_learning` - Adaptive learning (0.0 to 1.0)
  - `self_reflection` - Self reflection (0.0 to 1.0)
  - `empathy_expression` - Empathy expression (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          open_mindedness: float(),
          collaborative_communication: float(),
          adaptive_learning: float(),
          self_reflection: float(),
          empathy_expression: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the trait's openness and willingness to learn from others.
      positive: 1.2,
      # Baseline; the trait maintains its natural state without enhancement or detriment.
      neutral: 1.0,
      # Negative interactions challenge the trait's resilience, potentially causing withdrawal.
      negative: 0.8,
      # During conflict, this trait may lead to prioritizing harmony over winning arguments.
      conflict: 0.7
    },
    feedback_scenario: %{
      # Constructive feedback enhances humility by encouraging growth and reflection.
      constructive: 1.3,
      # Dismissive feedback can decrease the trait's positive influence by reducing openness.
      dismissive: 0.9,
      # Harsh feedback may cause defensiveness, reducing the trait's effectiveness.
      harsh: 0.7,
      # Supportive feedback significantly boosts the trait by fostering a secure environment.
      supportive: 1.4
    },
    task_nature: %{
      # Collaborative tasks enhance the trait by promoting shared learning and input.
      collaborative: 1.5,
      # Neutral; the trait operates at its natural baseline.
      independent: 1.0,
      # Competitive tasks may suppress the trait by encouraging self-focus over teamwork.
      competitive: 0.6,
      # Routine tasks slightly reduce the trait's prominence due to lack of new challenges.
      routine: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :humility,
    base_strength: 65,
    description: """
    Cognitive Humility represents a balanced understanding of one's own limitations and strengths. It involves an openness to new ideas and a willingness to consider others' perspectives. This trait influences behaviors such as active listening, adaptive learning, and collaborative communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ActiveListening,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Cognitive.CollaborativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Arrogance,
      PrismaticTraits.Cognitive.Dogmatism,
      PrismaticTraits.Cognitive.EgoCentrism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :open_mindedness,
      :collaborative_communication,
      :adaptive_learning,
      :self_reflection,
      :empathy_expression
    ],
    prompt_instructions: """
    Express humility through thoughtful consideration and openness.

    Specifically:
    - Maintain a respectful and inclusive tone
    - Use language that acknowledges limitations and invites discussion
    - Frame perspectives as part of a larger dialogue
    - Express emotions with empathy and understanding
    - Approach interactions with a focus on shared growth
    """,
    state: [
      open_mindedness: 0.75,
      collaborative_communication: 0.8,
      adaptive_learning: 0.85,
      self_reflection: 0.7,
      empathy_expression: 0.8
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Humility{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Humility.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Humility)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance humility by reinforcing openness and willingness to engage.
    %__MODULE__{
      state
      | open_mindedness: min(1.0, state.open_mindedness + 0.15),
        collaborative_communication: min(1.0, state.collaborative_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback challenges humility by decreasing openness and causing potential defensiveness.
    %__MODULE__{
      state
      | adaptive_learning: max(0.2, state.adaptive_learning - 0.2),
        self_reflection: max(0.2, state.self_reflection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances humility by fostering a sense of security and validation.
    %__MODULE__{
      state
      | empathy_expression: min(1.0, state.empathy_expression + 0.2),
        collaborative_communication: min(1.0, state.collaborative_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_task}) do
    # Competitive tasks can reduce humility by shifting focus away from collaborative efforts.
    %__MODULE__{
      state
      | open_mindedness: max(0.3, state.open_mindedness - 0.25),
        collaborative_communication: max(0.3, state.collaborative_communication - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Humility.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Humility.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    open_mindedness = Map.get(state, :open_mindedness, 0.75)
    collaborative_communication = Map.get(state, :collaborative_communication, 0.8)
    # Not directly used
    _adaptive_learning = Map.get(state, :adaptive_learning, 0.85)
    # Not directly used
    _self_reflection = Map.get(state, :self_reflection, 0.7)
    empathy_expression = Map.get(state, :empathy_expression, 0.8)

    """
    Emphasize humility by fostering open dialogue and expressing empathy.

    Specifically:
    - Encourage open-mindedness by valuing diverse perspectives
    - Enhance collaborative communication through inclusive language
    - Express empathy to build understanding and rapport
    - Frame discussions as opportunities for mutual learning and growth
    - Maintain a tone that respects all contributions as valid and important
    """
  end
end
