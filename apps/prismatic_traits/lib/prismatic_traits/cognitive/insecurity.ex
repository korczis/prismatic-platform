defmodule PrismaticTraits.Cognitive.Insecurity do
  @moduledoc """
  Insecurity trait implementation representing a deeply rooted sense of self-doubt and uncertainty.

  This trait reflects a tendency toward self-critical thinking and influences decision-making, social interactions, and emotional responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `self_doubt` - Self doubt (0.0 to 1.0)
  - `need_for_validation` - Need for validation (0.0 to 1.0)
  - `fear_of_failure` - Fear of failure (0.0 to 1.0)
  - `social_anxiety` - Social anxiety (0.0 to 1.0)
  - `overthinking` - Overthinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          self_doubt: float(),
          need_for_validation: float(),
          fear_of_failure: float(),
          social_anxiety: float(),
          overthinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide temporary reassurance, slightly bolstering confidence.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions exacerbate self-doubt, leading to withdrawal or defensive behavior.
      negative: 0.7,
      # Conflicts intensify feelings of inadequacy, potentially resulting in anxiety or avoidance.
      conflict: 0.6
    },
    social_setting: %{
      # Comfortable in known settings, maintaining baseline insecurity levels.
      familiar: 1.0,
      # Unfamiliar environments heighten feelings of vulnerability and self-consciousness.
      unfamiliar: 0.8,
      # Large groups increase the pressure of social comparison, lowering self-assurance.
      large_group: 0.7,
      # Intimate settings may allow for more open expression, slightly alleviating insecurity.
      intimate: 1.2
    },
    task_difficulty: %{
      # Successfully completing easy tasks can provide a confidence boost.
      easy: 1.1,
      # Baseline
      moderate: 1.0,
      # Challenging tasks can trigger fear of failure, leading to hesitation or procrastination.
      challenging: 0.8,
      # Overwhelming tasks may cause paralysis or avoidance due to fear of inadequacy.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :insecurity,
    base_strength: 70,
    description: """
    Insecurity represents a pervasive sense of inadequacy and doubt that often leads to overthinking and self-criticism.
    This trait influences behaviors such as seeking constant validation, and thinking patterns like second-guessing decisions.
    It affects communication styles by fostering a reserved or overly apologetic demeanor.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_perception,
      :decision_making,
      :emotional_resilience,
      :social_interactions,
      :communication_style
    ],
    prompt_instructions: """
    Express insecurity by highlighting uncertainty and the need for reassurance.

    Specifically:
    - Maintain a cautious and tentative tone, avoiding definitive statements.
    - Use language that reflects doubt or the need for validation, such as "perhaps," "I think," or "I'm not sure."
    - Frame discussions from a perspective of self-improvement and learning.
    - Allow for emotional vulnerability, acknowledging fears and uncertainties.
    - Approach interactions with a focus on listening and understanding rather than asserting opinions.
    """,
    state: [
      self_doubt: 0.8,
      need_for_validation: 0.75,
      fear_of_failure: 0.85,
      social_anxiety: 0.7,
      overthinking: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Insecurity{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Insecurity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Insecurity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback provides a temporary boost to self-esteem, reducing self-doubt and the need for validation.
    %__MODULE__{
      state
      | self_doubt: max(0.0, state.self_doubt - 0.2),
        need_for_validation: max(0.0, state.need_for_validation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism intensifies insecurity, increasing self-doubt and fear of failure.
    %__MODULE__{
      state
      | self_doubt: min(1.0, state.self_doubt + 0.2),
        fear_of_failure: min(1.0, state.fear_of_failure + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_event_unfamiliar}) do
    # Unfamiliar social events can trigger social anxiety and overthinking due to uncertainty.
    %__MODULE__{
      state
      | social_anxiety: min(1.0, state.social_anxiety + 0.2),
        overthinking: min(1.0, state.overthinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :personal_success}) do
    # Achieving personal success can temporarily ease fear of failure and self-doubt.
    %__MODULE__{
      state
      | fear_of_failure: max(0.0, state.fear_of_failure - 0.25),
        self_doubt: max(0.0, state.self_doubt - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Insecurity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Insecurity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    self_doubt = Map.get(state, :self_doubt, 0.8)
    need_for_validation = Map.get(state, :need_for_validation, 0.75)
    _fear_of_failure = Map.get(state, :fear_of_failure, 0.85)
    _social_anxiety = Map.get(state, :social_anxiety, 0.7)
    _overthinking = Map.get(state, :overthinking, 0.9)

    """
    Express insecurity by focusing on internal doubts and the desire for external reassurance.

    Specifically:
    - Acknowledge a sense of self-doubt with a reflective and introspective tone.
    - Emphasize the need for validation in interactions and decision-making.
    - Approach discussions with a focus on understanding and empathy.
    - Allow space for expressing uncertainties and vulnerabilities.
    - Maintain a gentle and considerate communication style to encourage open dialogue.
    """
  end
end
