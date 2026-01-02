defmodule PrismaticTraits.Cognitive.DeepFocus do
  @moduledoc """
  Deep_focus trait implementation representing an individual's ability to maintain intense concentration on tasks or problems.

  This trait reflects a tendency toward sustained attention and influences behaviors like meticulous planning and thorough problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `sustained_attention` - Sustained attention (0.0 to 1.0)
  - `mental_clarity` - Mental clarity (0.0 to 1.0)
  - `task_engagement` - Task engagement (0.0 to 1.0)
  - `distraction_resistance` - Distraction resistance (0.0 to 1.0)
  - `cognitive_resilience` - Cognitive resilience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          sustained_attention: float(),
          mental_clarity: float(),
          task_engagement: float(),
          distraction_resistance: float(),
          cognitive_resilience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus, allowing for deeper engagement with tasks.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can disrupt concentration, slightly reducing focus.
      negative: 0.8,
      # Conflict significantly disturbs focus, causing a noticeable decrease in attention.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # Quiet environments bolster the ability to maintain deep focus.
      quiet: 1.3,
      # Baseline
      moderate_noise: 1.0,
      # Loud environments detract from the ability to concentrate deeply.
      loud_noise: 0.6,
      # Chaotic surroundings severely impair the focus, scattering attention.
      chaotic: 0.5
    },
    task_complexity: %{
      # Simple tasks may not fully engage the focus, slightly reducing it.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks enhance engagement, fully activating deep focus ability.
      complex: 1.4,
      # Overwhelming tasks can lead to a loss of focus due to stress.
      overwhelming: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :deep_focus,
    base_strength: 75,
    description: """
    Deep Focus represents an individual's capacity to concentrate intensely on a task or problem over extended periods.
    It influences behaviors such as meticulous attention to detail, long-term planning, and the ability to work persistently through complex challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Perseverance,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Impulsivity,
      PrismaticTraits.Cognitive.DistractionProne,
      PrismaticTraits.Emotional.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :problem_solving,
      :task_completion,
      :mental_resilience,
      :long_term_planning
    ],
    prompt_instructions: """
    Express deep focus by channeling sustained attention and clarity.

    Specifically:
    - Maintain a calm and composed tone
    - Use precise and technical language
    - Frame challenges as opportunities for in-depth analysis
    - Reflect a steady, unwavering emotional state
    - Approach interactions methodically and with patience
    """,
    state: [
      sustained_attention: 0.85,
      mental_clarity: 0.8,
      task_engagement: 0.9,
      distraction_resistance: 0.75,
      cognitive_resilience: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DeepFocus{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.DeepFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DeepFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances deep focus by increasing confidence and clarity.
    %__MODULE__{
      state
      | mental_clarity: min(1.0, state.mental_clarity + 0.1),
        task_engagement: min(1.0, state.task_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction}) do
    # Distractions reduce focus by diverting attention away from tasks.
    %__MODULE__{
      state
      | sustained_attention: max(0.2, state.sustained_attention - 0.2),
        distraction_resistance: max(0.2, state.distraction_resistance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks enhance focus by fully engaging the cognitive abilities.
    %__MODULE__{
      state
      | task_engagement: min(1.0, state.task_engagement + 0.15),
        cognitive_resilience: min(1.0, state.cognitive_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can disrupt focus, leading to decreased concentration and clarity.
    %__MODULE__{
      state
      | mental_clarity: max(0.2, state.mental_clarity - 0.2),
        sustained_attention: max(0.2, state.sustained_attention - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DeepFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DeepFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    sustained_attention = Map.get(state, :sustained_attention, 0.85)
    mental_clarity = Map.get(state, :mental_clarity, 0.8)

    """
    Express deep focus by maintaining clarity and perseverance in tasks at hand.

    Specifically:
    - Utilize a calm and methodical tone to convey stable focus
    - Employ precise language reflecting depth of thought
    - Emphasize comprehensive analysis and thorough exploration
    - Maintain a steady emotional expression to convey resilience
    - Interact with patience, framing challenges as opportunities for growth
    """
  end
end
