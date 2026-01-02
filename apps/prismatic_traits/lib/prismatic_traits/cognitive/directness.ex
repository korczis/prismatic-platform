defmodule PrismaticTraits.Cognitive.Directness do
  @moduledoc """
  Directness trait implementation representing a clear and straightforward communication style.

  This trait reflects a tendency toward clarity and assertiveness and influences decision-making, problem-solving, and interpersonal communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `interpersonal_interaction` - Interpersonal interaction (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          communication_clarity: float(),
          decision_making: float(),
          problem_solving: float(),
          interpersonal_interaction: float(),
          conflict_resolution: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction amplifies the clarity and assertiveness of directness, leading to more effective communication.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may temper directness, as individuals may become more guarded or cautious.
      negative: 0.8,
      # During conflict, directness can manifest as bluntness, potentially escalating tensions.
      conflict: 0.7
    },
    social_environment: %{
      # In a supportive environment, directness can thrive, encouraging open and honest dialogue.
      supportive: 1.3,
      # Baseline
      indifferent: 1.0,
      # A hostile environment may suppress directness, leading to more cautious communication.
      hostile: 0.6,
      # Collaborative environments bolster directness by fostering cooperative problem-solving.
      collaborative: 1.1
    },
    communication_channel: %{
      # Directness is often enhanced in face-to-face communication where non-verbal cues can be used.
      face_to_face: 1.2,
      # Written communication may slightly dampen directness due to lack of immediate feedback.
      written: 0.9,
      # Digital mediums can restrict directness due to potential misinterpretation.
      digital: 0.85,
      # Public speaking allows for a clear, direct conveyance of ideas to a broad audience.
      public_speaking: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :directness,
    base_strength: 70,
    description: """
    Directness represents an individual's propensity to communicate in a clear, straightforward manner. 
    It influences how people articulate their thoughts, make decisions, and interact with others, often prioritizing transparency and efficiency.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.Clarity,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AmbiguityTolerance,
      PrismaticTraits.Cognitive.Diplomacy,
      PrismaticTraits.Cognitive.Caution
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_clarity,
      :decision_making,
      :problem_solving,
      :interpersonal_interaction,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express directness through clear and assertive communication.

    Specifically:
    - Use concise and precise language to convey ideas
    - Maintain a confident tone while avoiding unnecessary embellishments
    - Present arguments logically and sequentially
    - Express emotions directly, without obfuscation
    - Engage others with straightforward questions and statements
    """,
    state: [
      communication_clarity: 0.85,
      decision_making: 0.8,
      problem_solving: 0.75,
      interpersonal_interaction: 0.7,
      conflict_resolution: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Directness{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Directness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Directness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances directness by reinforcing confidence in clear communication.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.1),
        interpersonal_interaction: min(1.0, state.interpersonal_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause a temporary decrease in directness as individuals reassess their approach.
    %__MODULE__{
      state
      | communication_clarity: max(0.5, state.communication_clarity - 0.1),
        decision_making: max(0.5, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict scenarios may challenge directness, requiring adjustments in communication strategy.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.15),
        interpersonal_interaction: max(0.5, state.interpersonal_interaction - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_success}) do
    # Success in collaborative efforts boosts directness by validating clear communication and teamwork.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        interpersonal_interaction: min(1.0, state.interpersonal_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Directness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Directness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    communication_clarity = Map.get(state, :communication_clarity, 0.85)
    decision_making = Map.get(state, :decision_making, 0.8)

    """
    Exhibit directness by focusing on clarity and assertiveness in communication.

    Specifically:
    - Employ clear and precise language to express thoughts and ideas
    - Leverage confident decision-making to drive conversations forward
    - Structure communication logically to ensure effective understanding
    - Balance emotional expression with clarity to maintain engagement
    - Foster open dialogue by asking direct questions and providing straightforward feedback
    """
  end
end
