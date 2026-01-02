defmodule PrismaticTraits.Cognitive.Attentiveness do
  @moduledoc """
  Attentiveness trait implementation representing a heightened state of awareness and focus.

  This trait reflects a tendency toward noticing details and influences precision in tasks, responsiveness to changes, and active engagement in interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `focus_sustainability` - Focus sustainability (0.0 to 1.0)
  - `detail_recognition` - Detail recognition (0.0 to 1.0)
  - `task_completion_efficiency` - Task completion efficiency (0.0 to 1.0)
  - `response_timeliness` - Response timeliness (0.0 to 1.0)
  - `environmental_awareness` - Environmental awareness (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          focus_sustainability: float(),
          detail_recognition: float(),
          task_completion_efficiency: float(),
          response_timeliness: float(),
          environmental_awareness: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as praise or encouragement, enhances attentiveness by boosting motivation and focus.
      positive: 1.2,
      # Baseline, where there is no significant external influence on attentiveness.
      neutral: 1.0,
      # Negative interactions, like criticism, might distract or reduce focus, thus lowering attentiveness.
      negative: 0.8,
      # During conflict, attentiveness may be hindered as emotional responses can overshadow cognitive focus.
      conflict: 0.7
    },
    task_complexity: %{
      # Baseline, simple tasks require standard levels of attentiveness.
      simple: 1.0,
      # Moderate complexity tasks increase attentiveness as they require more cognitive engagement.
      moderate: 1.1,
      # Complex tasks significantly boost attentiveness as they demand high levels of focus and mental resources.
      complex: 1.3,
      # Overwhelming tasks can reduce attentiveness due to stress and cognitive overload.
      overwhelming: 0.9
    },
    environmental_factors: %{
      # Quiet environments enhance attentiveness by minimizing distractions.
      quiet: 1.2,
      # Baseline, where the environment has standard noise levels.
      moderate_noise: 1.0,
      # Noisy environments can decrease attentiveness due to increased distractions.
      noisy: 0.8,
      # Chaotic environments significantly impact attentiveness negatively, making focus challenging.
      chaotic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :attentiveness,
    base_strength: 70,
    description: """
    Attentiveness represents an individual's capacity to concentrate and maintain focus on tasks or interactions.
    This trait influences behaviors such as careful observation, detail orientation, and the ability to notice subtle changes in the environment.
    Individuals with high attentiveness are often proactive in addressing issues and excel in tasks requiring sustained focus.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.ActiveListening,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DistractionProne,
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.Carelessness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :focus_sustainability,
      :detail_recognition,
      :task_completion_efficiency,
      :response_timeliness,
      :environmental_awareness
    ],
    prompt_instructions: """
    Express attentiveness by maintaining a clear and focused narrative.

    Specifically:
    - Use precise and concise language to convey thoughts
    - Highlight key details and observations
    - Adopt a calm and steady tone to reflect focus
    - Maintain an open perspective to new information
    - Balance emotional engagement with cognitive clarity
    """,
    state: [
      focus_sustainability: 0.75,
      detail_recognition: 0.8,
      task_completion_efficiency: 0.7,
      response_timeliness: 0.75,
      environmental_awareness: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Attentiveness{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Attentiveness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Attentiveness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances attentiveness by increasing motivation and engagement, leading to improved focus sustainability and detail recognition.
    %__MODULE__{
      state
      | focus_sustainability: min(1.0, state.focus_sustainability + 0.1),
        detail_recognition: min(1.0, state.detail_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction}) do
    # Distractions reduce attentiveness by shifting focus away from the task, decreasing focus sustainability and task completion efficiency.
    %__MODULE__{
      state
      | focus_sustainability: max(0.2, state.focus_sustainability - 0.2),
        task_completion_efficiency: max(0.2, state.task_completion_efficiency - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_complexity_task}) do
    # Engaging with a high complexity task increases attentiveness as it demands greater cognitive resources, enhancing focus sustainability and detail recognition.
    %__MODULE__{
      state
      | focus_sustainability: min(1.0, state.focus_sustainability + 0.15),
        detail_recognition: min(1.0, state.detail_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_noise}) do
    # Environmental noise can hinder attentiveness by creating distractions, reducing environmental awareness and response timeliness.
    %__MODULE__{
      state
      | environmental_awareness: max(0.2, state.environmental_awareness - 0.2),
        response_timeliness: max(0.2, state.response_timeliness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Attentiveness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Attentiveness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    focus_sustainability = Map.get(state, :focus_sustainability, 0.75)
    detail_recognition = Map.get(state, :detail_recognition, 0.8)
    task_completion_efficiency = Map.get(state, :task_completion_efficiency, 0.7)

    """
    Express attentiveness by focusing on precise details and maintaining a structured thought process.

    Specifically:
    - Use clear and concise language to express ideas
    - Prioritize important details and observations in communication
    - Maintain a calm and deliberate tone to convey focus
    - Balance emotional engagement with cognitive clarity
    - Be proactive in identifying and addressing potential issues

    Ensure that focus sustainability is supported by reducing distractions and maintaining a clear goal.
    """
  end
end
