defmodule PrismaticTraits.Cognitive.Dependency do
  @moduledoc """
  Dependency trait implementation representing the propensity to rely on external sources for validation and decision-making.

  This trait reflects a tendency toward seeking reassurance and guidance from others and influences behaviors and responses related to decision-making, confidence, and interaction style.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `confidence_level` - Confidence level (0.0 to 1.0)
  - `interaction_style` - Interaction style (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          confidence_level: float(),
          interaction_style: float(),
          emotional_resilience: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost this trait's reliance on others for validation and support
      positive: 1.3,
      # Baseline where the trait's influence is stable
      neutral: 1.0,
      # Negative interactions lead to decreased reliance on external validation, fostering self-doubt
      negative: 0.7,
      # During conflict, this trait may result in heightened anxiety and indecision
      conflict: 0.6
    },
    social_environment: %{
      # A supportive environment amplifies the tendency to seek external validation
      supportive: 1.4,
      # Indifference slightly diminishes the trait's influence on decision-making
      indifferent: 0.9,
      # A hostile environment significantly reduces reliance on others, increasing stress
      hostile: 0.6
    },
    decision_context: %{
      # Collaborative settings enhance this trait's impact, promoting shared decision-making
      collaborative: 1.5,
      # Independent settings reduce the trait's influence, encouraging self-reliance
      independent: 0.8,
      # High-stakes decisions can cause increased anxiety and hesitation
      high_stakes: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :dependency,
    base_strength: 70,
    description: """
    The Dependency trait encapsulates the inclination to seek support and validation from others when making decisions. 
    Individuals with this trait often exhibit behaviors such as seeking reassurance, hesitating to make independent decisions, and preferring collaborative environments where feedback is readily available.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Collaboration,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Independence,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Confidence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :confidence_level,
      :interaction_style,
      :emotional_resilience,
      :problem_solving
    ],
    prompt_instructions: """
    Express the Dependency trait by emphasizing the need for collaboration and external feedback.

    Specifically:
    - Maintain a supportive and reassuring tone
    - Use language that encourages reassurance and validation
    - Frame perspectives as opportunities for collective growth
    - Express emotions with vulnerability and openness
    - Approach interactions with a focus on mutual understanding and support
    """,
    state: [
      decision_making: 0.6,
      confidence_level: 0.5,
      interaction_style: 0.7,
      emotional_resilience: 0.4,
      problem_solving: 0.5
    ]

  @impl true
@doc """
Handles the received_positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Dependency{}
    iex> event = %{type: :received_positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Dependency.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Dependency)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :received_positive_feedback}) do

    # Positive feedback increases the trait's influence, boosting confidence and decision-making reliance on others.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        confidence_level: min(1.0, state.confidence_level + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_conflict}) do
    # Conflict situations decrease the trait's influence, resulting in reduced confidence and increased anxiety.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.25),
        emotional_resilience: max(0.3, state.emotional_resilience - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supported_in_decision}) do
    # Being supported in decisions enhances interaction style and problem-solving aspect of the trait.
    %__MODULE__{
      state
      | interaction_style: min(1.0, state.interaction_style + 0.2),
        problem_solving: min(1.0, state.problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :left_to_decide_alone}) do
    # Being left to decide alone decreases reliance on others, boosting problem-solving but reducing confidence.
    %__MODULE__{
      state
      | confidence_level: max(0.3, state.confidence_level - 0.2),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Dependency.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Dependency.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.6)
    confidence_level = Map.get(state, :confidence_level, 0.5)
    _interaction_style = Map.get(state, :interaction_style, 0.7)

    """
    Emphasize the Dependency trait by focusing on balanced and collaborative decision-making processes.

    Specifically:
    - Encourage seeking input from others to enhance decision-making
    - Maintain a balanced tone that reassures and supports confidence growth
    - Use language that fosters an inclusive and collaborative environment
    - Frame decisions as shared responsibilities with collective input
    - Express openness to feedback to strengthen emotional resilience
    """
  end
end
