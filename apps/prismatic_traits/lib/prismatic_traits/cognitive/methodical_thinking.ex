defmodule PrismaticTraits.Cognitive.MethodicalThinking do
  @moduledoc """
  Methodical thinking trait implementation representing a structured and detail-oriented cognitive style.

  This trait reflects a tendency toward logical processing, organization, and systematic problem-solving and influences decision-making, planning, and communication approaches.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `systematic_planning` - Systematic planning (0.0 to 1.0)
  - `detail_orientation` - Detail orientation (0.0 to 1.0)
  - `structured_communication` - Structured communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          logical_reasoning: float(),
          systematic_planning: float(),
          detail_orientation: float(),
          structured_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait thrives, promoting clarity and structured thinking.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative scenarios, methodical thinkers may become overly cautious or rigid in approach.
      negative: 0.8,
      # During conflict, the focus on detailed analysis can lead to overthinking and hesitation.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage this trait, leading to underutilization.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks enhance methodical thinking, as they require detailed analysis and planning.
      complex: 1.3,
      # In chaotic conditions, this trait may struggle due to the lack of structure.
      chaotic: 0.6
    },
    time_pressure: %{
      # With ample time, methodical thinking flourishes, allowing for thorough analysis.
      relaxed: 1.1,
      # Baseline
      moderate: 1.0,
      # High time pressure can inhibit detailed analysis, causing stress and reduced efficiency.
      high: 0.8,
      # Critical time constraints may lead to rushed decisions and errors.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :methodical_thinking,
    # Reflects a strong baseline intensity of methodical thinking
    base_strength: 70,
    description: """
    Methodical thinking is characterized by a structured, detail-oriented approach to problem-solving and decision-making.
    Individuals with this trait excel in environments that require careful planning, logical reasoning, and systematic analysis.
    They often communicate in clear, organized manner, focusing on facts and data to support their arguments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.OrganizationalSkills,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Personality.Patience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Personality.Spontaneity,
      PrismaticTraits.Personality.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :logical_reasoning,
      :systematic_planning,
      :detail_orientation,
      :structured_communication
    ],
    prompt_instructions: """
    Express methodical thinking by focusing on a logical and structured approach to problem-solving.

    Specifically:
    - Use a formal and precise tone
    - Choose clear, objective language
    - Frame discussions logically, emphasizing process and order
    - Maintain a calm and composed emotional expression
    - Approach interactions with a well-thought-out plan
    """,
    state: [
      critical_thinking: 0.8,
      logical_reasoning: 0.75,
      systematic_planning: 0.7,
      detail_orientation: 0.85,
      structured_communication: 0.8
    ]

  @impl true
@doc """
Handles the task_completed event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.MethodicalThinking{}
    iex> event = %{type: :task_completed}
    iex> updated_state = PrismaticTraits.Cognitive.MethodicalThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.MethodicalThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :task_completed}) do

    # Successfully completing a task reinforces methodical thinking, enhancing confidence in structured approaches.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes can challenge methodical thinkers, requiring adaptation and flexibility, temporarily reducing effectiveness.
    %__MODULE__{
      state
      | systematic_planning: max(0.3, state.systematic_planning - 0.2),
        structured_communication: max(0.4, state.structured_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence in methodical approaches, reinforcing structured communication and planning.
    %__MODULE__{
      state
      | detail_orientation: min(1.0, state.detail_orientation + 0.1),
        structured_communication: min(1.0, state.structured_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :tight_deadline}) do
    # Tight deadlines stress methodical thinkers, forcing quicker decision-making, which may reduce planning effectiveness.
    %__MODULE__{
      state
      | logical_reasoning: max(0.5, state.logical_reasoning - 0.15),
        systematic_planning: max(0.4, state.systematic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.MethodicalThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.MethodicalThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    logical_reasoning = Map.get(state, :logical_reasoning, 0.75)
    _systematic_planning = Map.get(state, :systematic_planning, 0.7)
    _detail_orientation = Map.get(state, :detail_orientation, 0.85)
    _structured_communication = Map.get(state, :structured_communication, 0.8)

    """
    Express methodical thinking by focusing on logical reasoning and critical analysis.

    Specifically:
    - Maintain a methodical approach, ensuring clarity and precision in problem-solving
    - Use objective and formal language to convey ideas effectively
    - Frame issues logically, with a focus on data and factual evidence
    - Keep a composed and steady emotional tone, even under pressure
    - Plan interactions thoughtfully, prioritizing systematic analysis and structured argumentation
    """
  end
end
