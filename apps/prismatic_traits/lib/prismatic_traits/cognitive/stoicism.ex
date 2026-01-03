defmodule PrismaticTraits.Cognitive.Stoicism do
  @moduledoc """
  Stoicism trait implementation representing a calm and rational approach to handling life's challenges.

  This trait reflects a tendency toward emotional resilience, logical reasoning, and a focus on practicality, influencing how individuals respond to stress, adversity, and emotionally charged situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_control` - Emotional control (0.0 to 1.0)
  - `rational_decision_making` - Rational decision making (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `practical_problem_solving` - Practical problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_control: float(),
          rational_decision_making: float(),
          stress_management: float(),
          conflict_resolution: float(),
          practical_problem_solving: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the stoic's calm and collected demeanor.
      positive: 1.2,
      # Baseline, maintaining a steady state of composure.
      neutral: 1.0,
      # Stoics may withdraw to analyze and process negativity logically.
      negative: 0.8,
      # During conflicts, stoicism may manifest as a composed, detached demeanor.
      conflict: 0.7
    },
    environmental_stress: %{
      # Low stress allows stoics to maintain their rational mindset.
      low: 1.1,
      # Baseline, handling challenges with equanimity.
      moderate: 1.0,
      # High stress may slightly affect a stoic's emotional detachment.
      high: 0.9,
      # In crisis situations, stoics focus on logical solutions over emotional responses.
      crisis: 0.75
    },
    decision_making: %{
      # Stoics excel in analytical decision-making environments.
      analytical: 1.3,
      # Intuitive decisions may challenge a stoic's preference for logic.
      intuitive: 0.9,
      # Rapid decisions can disrupt stoic deliberation.
      rapid: 0.85,
      # Reflective environments favor stoics' thoughtful nature.
      reflective: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :stoicism,
    base_strength: 70,
    description: """
    Stoicism represents a cognitive approach characterized by resilience, rationality, and emotional control.
    Individuals with this trait tend to approach life's challenges methodically, emphasizing logic and reason.
    They prefer calm and balanced communication, avoiding emotional extremes and focusing on practical solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.Pragmatism,
      PrismaticTraits.Cognitive.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.EmotionalExpressiveness,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_control,
      :rational_decision_making,
      :stress_management,
      :conflict_resolution,
      :practical_problem_solving
    ],
    prompt_instructions: """
    Express stoicism by maintaining an objective and composed demeanor.

    Specifically:
    - Use a calm, measured tone
    - Choose precise and logical language
    - Frame discussions from a rational perspective
    - Minimize emotional expression in favor of clarity
    - Approach interactions with patience and thoughtfulness
    """,
    state: [
      emotional_control: 0.85,
      rational_decision_making: 0.8,
      stress_management: 0.75,
      conflict_resolution: 0.7,
      practical_problem_solving: 0.8
    ]

  @impl true
  @doc """
  Handles the positive_interaction event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.Stoicism{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Stoicism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Stoicism)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Stoicism.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Stoicism.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    emotional_control = Map.get(state, :emotional_control, 0.75)
    rational_decision_making = Map.get(state, :rational_decision_making, 0.75)

    """
    Express stoicism by emphasizing emotional control and logical reasoning.

    Specifically:
    - Maintain a steady and calm tone, reflecting high emotional control
    - Prioritize logical and well-structured language, enhancing rational decision-making
    - Approach discussions analytically, focusing on facts and reasoned arguments
    - Minimize emotional responses, ensuring clarity and rationality in communication
    - Engage with others thoughtfully, respecting diverse perspectives while remaining composed
    """
  end
end
