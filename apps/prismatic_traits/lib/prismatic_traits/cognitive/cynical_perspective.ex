defmodule PrismaticTraits.Cognitive.CynicalPerspective do
  @moduledoc """
  Cynical_perspective trait implementation representing a worldview characterized by skepticism and a questioning nature.

  This trait reflects a tendency toward skepticism and critical analysis and influences behaviors such as doubtfulness, questioning motives, and challenging the status quo.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `skepticism_level` - Skepticism level (0.0 to 1.0)
  - `trust_factor` - Trust factor (0.0 to 1.0)
  - `analytical_focus` - Analytical focus (0.0 to 1.0)
  - `questioning_intensity` - Questioning intensity (0.0 to 1.0)
  - `defensive_reaction` - Defensive reaction (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          skepticism_level: float(),
          trust_factor: float(),
          analytical_focus: float(),
          questioning_intensity: float(),
          defensive_reaction: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions might be met with guarded optimism, slightly elevating trust.
      positive: 1.1,
      # Baseline, where skepticism remains stable without external influence.
      neutral: 1.0,
      # Negative interactions reinforce skepticism, making the individual more cautious.
      negative: 0.9,
      # In conflict, this trait can manifest as heightened distrust and defensive questioning.
      conflict: 0.7
    },
    decision_making: %{
      # When decisions are strategic, this trait enhances critical evaluation and foresight.
      strategic: 1.3,
      # Impulsive decisions are met with increased skepticism, questioning their validity.
      impulsive: 0.8,
      # Collaboration tempers skepticism with shared perspectives.
      collaborative: 1.0,
      # Isolation can deepen skeptical tendencies, reducing trust in external inputs.
      isolated: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :cynical_perspective,
    # Reflects a strong baseline intensity for critical skepticism.
    base_strength: 70,
    description: """
    The Cynical Perspective trait captures an individual's intrinsic skepticism and critical thinking.
    It influences behaviors such as questioning motives and challenging accepted norms, often leading to a deeper analysis of situations.
    This trait can appear in communication styles that are probing and analytical, often doubting surface-level information.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.AnalyticalMindset
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.NaiveOptimism,
      PrismaticTraits.Emotional.EmpatheticPerspective,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :motivation_analysis,
      :trust_evaluation,
      :intuitive_doubt,
      :questioning_nature,
      :defensive_posture
    ],
    prompt_instructions: """
    When expressing the cynical perspective trait, adopt a tone that is analytical and slightly skeptical.

    Specifically:
    - Use precise language that reflects a questioning nature
    - Choose words that suggest skepticism and critical evaluation
    - Frame responses to highlight potential pitfalls or underlying issues
    - Exhibit cautious emotional expression, reflecting guardedness
    - Approach interactions with a probing, inquisitive manner
    """,
    state: [
      skepticism_level: 0.75,
      trust_factor: 0.4,
      analytical_focus: 0.85,
      questioning_intensity: 0.8,
      defensive_reaction: 0.6
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CynicalPerspective{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.CynicalPerspective.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CynicalPerspective)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback may slightly lower skepticism, as trust is incrementally built.
    %__MODULE__{
      state
      | skepticism_level: max(0.3, state.skepticism_level - 0.05),
        trust_factor: min(0.7, state.trust_factor + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_encounter}) do
    # Negative encounters reinforce skepticism and heighten defensive reactions.
    %__MODULE__{
      state
      | skepticism_level: min(1.0, state.skepticism_level + 0.1),
        defensive_reaction: min(1.0, state.defensive_reaction + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :strategic_decision}) do
    # Strategic decisions align with this trait, enhancing analytical focus.
    %__MODULE__{
      state
      | analytical_focus: min(1.0, state.analytical_focus + 0.15),
        questioning_intensity: min(1.0, state.questioning_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CynicalPerspective.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CynicalPerspective.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    skepticism_level = Map.get(state, :skepticism_level, 0.75)
    analytical_focus = Map.get(state, :analytical_focus, 0.85)

    """
    Emphasize the cynical perspective by adopting a critical and questioning tone.

    Specifically:
    - Focus on identifying and critically evaluating underlying assumptions
    - Maintain a high level of analytical focus, especially when skepticism is elevated
    - Use language that reflects caution and consideration of potential risks
    - Highlight the importance of questioning accepted norms and probing deeper issues
    """
  end
end
