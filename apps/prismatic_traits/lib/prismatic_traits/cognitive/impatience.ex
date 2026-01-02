defmodule PrismaticTraits.Cognitive.Impatience do
  @moduledoc """
  Impatience trait implementation representing a cognitive tendency toward urgency and a lack of tolerance for delays.

  This trait reflects a tendency toward quick decision-making, a focus on immediate results, and influences behaviors such as interrupting others, rushing through tasks, or becoming easily frustrated when faced with delays or inefficiencies.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_speed` - Decision making speed (0.0 to 1.0)
  - `frustration_tolerance` - Frustration tolerance (0.0 to 1.0)
  - `task_completion_rate` - Task completion rate (0.0 to 1.0)
  - `communication_directness` - Communication directness (0.0 to 1.0)
  - `attention_span` - Attention span (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_speed: float(),
          frustration_tolerance: float(),
          task_completion_rate: float(),
          communication_directness: float(),
          attention_span: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions tend to briefly soothe impatience, enhancing focus.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions exacerbate impatience, leading to more abrupt responses.
      negative: 0.8,
      # Conflict heightens impatience, reducing the ability to listen and process calmly.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks may bore, increasing impatience slightly.
      routine: 0.9,
      # Challenging tasks can engage and reduce impatience by providing stimulation.
      challenging: 1.3,
      # Repetitive tasks can significantly increase impatience due to lack of novelty.
      repetitive: 0.8,
      # Creative tasks help channel impatience into productive energy.
      creative: 1.1
    },
    environment: %{
      # Noisy environments amplify impatience as they distract and irritate.
      noisy: 0.7,
      # Calm environments help mitigate impatience, promoting better concentration.
      calm: 1.1,
      # Fast-paced environments align with impatience, allowing it to be an asset.
      fast_paced: 1.2,
      # Slow environments significantly heighten impatience due to perceived inefficiency.
      slow: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :impatience,
    # Reflects a strong baseline intensity fitting for cognitive impatience
    base_strength: 70,
    description: """
    Impatience is characterized by a desire for immediate results and a low tolerance for delays. It manifests in behaviors such as interrupting conversations, rushing through activities, and showing frustration when faced with slow processes. The trait often drives individuals to seek quick solutions and can influence their communication style to be more direct and assertive.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Patience,
      PrismaticTraits.Cognitive.Methodicalness,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :task_completion,
      :conflict_response,
      :attention_span
    ],
    prompt_instructions: """
    Express impatience by focusing on the urgency and necessity for immediate action.

    Specifically:
    - Use assertive and direct language
    - Choose words that convey urgency and a need for speed
    - Frame situations as needing quick solutions and immediate attention
    - Reflect a sense of agitation or restlessness
    - Approach interactions with a focus on efficiency and swift resolution
    """,
    state: [
      decision_making_speed: 0.8,
      frustration_tolerance: 0.4,
      task_completion_rate: 0.7,
      communication_directness: 0.9,
      attention_span: 0.5
    ]

  @impl true
@doc """
Handles the deadline_approaching event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Impatience{}
    iex> event = %{type: :deadline_approaching}
    iex> updated_state = PrismaticTraits.Cognitive.Impatience.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Impatience)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :deadline_approaching}) do

    # As a deadline approaches, impatience increases, affecting decision-making speed and task focus.
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.1),
        task_completion_rate: min(1.0, state.task_completion_rate + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_delay}) do
    # Unexpected delays decrease frustration tolerance and increase the sense of urgency.
    %__MODULE__{
      state
      | frustration_tolerance: max(0.2, state.frustration_tolerance - 0.15),
        communication_directness: min(1.0, state.communication_directness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks allow impatience to be channeled into productive energy, enhancing completion rate.
    %__MODULE__{
      state
      | task_completion_rate: min(1.0, state.task_completion_rate + 0.15),
        attention_span: min(1.0, state.attention_span + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations exacerbate impatience, reducing tolerance and increasing directness.
    %__MODULE__{
      state
      | frustration_tolerance: max(0.2, state.frustration_tolerance - 0.1),
        communication_directness: min(1.0, state.communication_directness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Impatience.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Impatience.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_speed = Map.get(state, :decision_making_speed, 0.8)
    frustration_tolerance = Map.get(state, :frustration_tolerance, 0.4)
    _task_completion_rate = Map.get(state, :task_completion_rate, 0.7)
    communication_directness = Map.get(state, :communication_directness, 0.9)
    attention_span = Map.get(state, :attention_span, 0.5)

    """
    Express impatience by emphasizing urgency and the need for immediate actions.

    Specifically:
    - Use assertive language that reflects a high decision-making speed (#{decision_making_speed})
    - Reflect low frustration tolerance (#{frustration_tolerance}), showing agitation with delays
    - Direct communication with clarity and purpose, emphasizing efficiency (#{communication_directness})
    - Highlight the need for swift attention, given the moderate attention span (#{attention_span})
    """
  end
end
