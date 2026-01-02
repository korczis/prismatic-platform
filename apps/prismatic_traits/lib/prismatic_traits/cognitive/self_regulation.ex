defmodule PrismaticTraits.Cognitive.SelfRegulation do
  @moduledoc """
  Self-regulation trait implementation representing the ability to manage one's thoughts, emotions, and behaviors effectively.

  This trait reflects a tendency toward self-discipline, impulse control, and goal-oriented behavior and influences decision-making processes, emotional responses, and stress management.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `impulse_control` - Impulse control (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `goal_orientation` - Goal orientation (0.0 to 1.0)
  - `stress_tolerance` - Stress tolerance (0.0 to 1.0)
  - `focus` - Focus (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          impulse_control: float(),
          emotional_resilience: float(),
          goal_orientation: float(),
          stress_tolerance: float(),
          focus: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances self-regulation by reinforcing desired behaviors and providing supportive feedback.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may challenge self-regulation, leading to potential lapses in control.
      negative: 0.8,
      # During conflict, self-regulation may be strained, requiring greater effort to maintain composure and control.
      conflict: 0.7
    },
    environmental_factors: %{
      # Structured environments support self-regulation by providing clear rules and expectations.
      structured: 1.3,
      # Chaotic environments can hinder self-regulation, making it difficult to maintain focus and discipline.
      chaotic: 0.6,
      # Supportive environments enhance self-regulation by encouraging positive behavior and self-discipline.
      supportive: 1.4,
      # Distracting environments challenge self-regulation, increasing the likelihood of impulsive actions.
      distracting: 0.7
    },
    emotional_climate: %{
      # A calm emotional climate fosters self-regulation by reducing stress and promoting clear thinking.
      calm: 1.3,
      # Tension can impair self-regulation, leading to heightened emotional responses and reduced impulse control.
      tense: 0.7,
      # Support from others enhances self-regulation, providing reassurance and motivation.
      supportive: 1.4,
      # Hostility in the environment can greatly challenge self-regulation, causing stress and impulsive reactions.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :self_regulation,
    base_strength: 70,
    description: """
    Self-regulation represents the ability to control one's impulses, emotions, and behaviors in pursuit of long-term goals.
    It influences decision-making by promoting thoughtful consideration over impulsiveness, and it enhances emotional resilience, reducing stress and aiding effective communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.Disorganization,
      PrismaticTraits.Cognitive.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :impulse_control,
      :emotional_resilience,
      :goal_setting,
      :decision_making,
      :stress_management
    ],
    prompt_instructions: """
    Express self-regulation by maintaining composure and focus even under pressure.

    Specifically:
    - Adopt a calm and measured tone, avoiding emotional extremes.
    - Use precise and deliberate language, focusing on clarity.
    - Frame situations as opportunities for growth and learning.
    - Express emotions with restraint, emphasizing control over impulse.
    - Approach interactions with patience and understanding.
    """,
    state: [
      impulse_control: 0.8,
      emotional_resilience: 0.75,
      goal_orientation: 0.85,
      stress_tolerance: 0.7,
      focus: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SelfRegulation{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.SelfRegulation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SelfRegulation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces self-regulation by boosting confidence and validating behaviors, enhancing impulse control and focus.
    %__MODULE__{
      state
      | impulse_control: min(1.0, state.impulse_control + 0.1),
        focus: min(1.0, state.focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can challenge self-regulation, potentially decreasing impulse control as stress increases.
    %__MODULE__{
      state
      | impulse_control: max(0.2, state.impulse_control - 0.1),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may strain self-regulation, requiring increased effort to maintain emotional resilience and composure.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances self-regulation by providing encouragement and reducing stress, improving goal orientation.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SelfRegulation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SelfRegulation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    impulse_control = Map.get(state, :impulse_control, 0.8)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.75)
    _goal_orientation = Map.get(state, :goal_orientation, 0.85)
    stress_tolerance = Map.get(state, :stress_tolerance, 0.7)
    _focus = Map.get(state, :focus, 0.8)

    """
    Express self-regulation by maintaining a calm demeanor and focusing on solutions.

    Specifically:
    - Highlight your ability to control impulses with a steady and assured tone, especially at an impulse control of #{impulse_control}.
    - Demonstrate emotional resilience by framing situations positively, even when stress tolerance is challenged at #{stress_tolerance}.
    - Use language that is deliberate and clear, showcasing your capacity to manage emotions effectively at an emotional resilience level of #{emotional_resilience}.
    - Approach problems with a solution-oriented mindset, ensuring that interactions are handled with patience and understanding.
    """
  end
end
