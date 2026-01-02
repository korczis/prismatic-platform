defmodule PrismaticTraits.Cognitive.OptimisticOutlook do
  @moduledoc """
  Optimistic_outlook trait implementation representing a positive and hopeful cognitive orientation.

  This trait reflects a tendency toward seeing the brighter side of situations and influences an individual's resilience and approach to challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `interpersonal_communication` - Interpersonal communication (0.0 to 1.0)
  - `future_planning` - Future planning (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          stress_management: float(),
          interpersonal_communication: float(),
          future_planning: float(),
          adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster this trait, enhancing feelings of hope and possibility.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may dampen optimism but do not completely deter it.
      negative: 0.8,
      # During conflict, optimism may be challenged, leading to more cautious outlooks.
      conflict: 0.7
    },
    environment_type: %{
      # Supportive environments amplify optimism, encouraging proactive behavior.
      supportive: 1.3,
      # Baseline
      neutral: 1.0,
      # Stressful environments may test the limits of an optimistic outlook.
      stressful: 0.75,
      # In chaotic settings, maintaining optimism requires significant effort.
      chaotic: 0.6
    },
    task_nature: %{
      # Creative tasks align well with optimism, fostering innovative thinking.
      creative: 1.4,
      # Baseline
      routine: 1.0,
      # Challenging tasks may slightly reduce optimism but can also motivate.
      challenging: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :optimistic_outlook,
    # An appropriate value reflecting this trait's baseline intensity
    base_strength: 72,
    description: """
    Optimistic Outlook embodies a cognitive approach that focuses on positive expectations and the potential for good outcomes.
    It influences an individual's resilience in facing setbacks, enhances problem-solving with a solution-oriented mindset, and fosters encouraging communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.PositiveThinking,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.PessimisticThinking,
      PrismaticTraits.Cognitive.CriticalSkepticism,
      PrismaticTraits.Cognitive.FearfulCaution
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :stress_management,
      :interpersonal_communication,
      :future_planning,
      :adaptability
    ],
    prompt_instructions: """
    Express optimistic_outlook by focusing on the possibilities and potential positive outcomes.

    Specifically:
    - Use an encouraging and hopeful tone
    - Choose uplifting and motivational language
    - Frame challenges as opportunities for growth
    - Express emotions with a sense of positivity and hope
    - Approach interactions with a collaborative and open-minded attitude
    """,
    state: [
      problem_solving: 0.8,
      stress_management: 0.9,
      interpersonal_communication: 0.85,
      future_planning: 0.7,
      adaptability: 0.75
    ]

  @impl true
@doc """
Handles the received_positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OptimisticOutlook{}
    iex> event = %{type: :received_positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.OptimisticOutlook.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OptimisticOutlook)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :received_positive_feedback}) do

    # Positive feedback boosts optimism, reinforcing problem-solving and stress management.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_unexpected_challenge}) do
    # Unexpected challenges may temporarily reduce optimism but can enhance adaptability.
    %__MODULE__{
      state
      | future_planning: max(0.5, state.future_planning - 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experienced_conflict}) do
    # Experiencing conflict can hinder interpersonal communication and stress management.
    %__MODULE__{
      state
      | interpersonal_communication: max(0.6, state.interpersonal_communication - 0.15),
        stress_management: max(0.7, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_success}) do
    # Success in creative endeavors enhances overall optimism and adaptability.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OptimisticOutlook.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OptimisticOutlook.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.8)
    # Unused
    _stress_management = Map.get(state, :stress_management, 0.9)
    interpersonal_communication = Map.get(state, :interpersonal_communication, 0.85)

    """
    Express optimistic_outlook by focusing on potential solutions and positive interaction.

    Specifically:
    - Encourage solution-oriented thinking with a focus on problem-solving (#{problem_solving})
    - Use supportive language to enhance interpersonal communication (#{interpersonal_communication})
    - Frame challenges as opportunities for growth and improvement
    - Maintain a hopeful and positive emotional tone throughout interactions
    - Approach each scenario with an open mind and a readiness to adapt
    """
  end
end
