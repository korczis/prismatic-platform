defmodule PrismaticTraits.Cognitive.Innovation do
  @moduledoc """
  Innovation trait implementation representing the innate drive to explore new ideas, methodologies, and solutions.

  This trait reflects a tendency toward creative problem-solving and influences a proactive approach to change and adaptation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `lateral_thinking` - Lateral thinking (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `visionary_ideation` - Visionary ideation (0.0 to 1.0)
  - `adaptive_strategy` - Adaptive strategy (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_problem_solving: float(),
          lateral_thinking: float(),
          risk_taking: float(),
          visionary_ideation: float(),
          adaptive_strategy: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel creativity and energize innovative thinking.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative feedback can hinder creative flow but also challenge to improve.
      negative: 0.9,
      # Conflict often stifles innovation due to a focus on defense rather than creativity.
      conflict: 0.7
    },
    environment: %{
      # A stable environment may reduce the urgency for innovation.
      stable: 0.8,
      # A dynamic setting stimulates creative responses to changing conditions.
      dynamic: 1.4,
      # Restrictive environments can suppress innovative efforts due to limitations.
      restrictive: 0.6,
      # Supportive environments enhance innovative thinking by providing resources and encouragement.
      supportive: 1.5
    },
    task_complexity: %{
      # Simple tasks might not fully engage the innovative trait.
      simple: 0.9,
      # Moderate complexity provides a balance that fosters innovation.
      moderate: 1.2,
      # Complex tasks stimulate deeper innovative thinking and problem-solving.
      complex: 1.3,
      # Ambiguity encourages exploration and novel solutions.
      ambiguous: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :innovation,
    # Reflects a strong baseline intensity for innovation
    base_strength: 72,
    description: """
    Innovation is the cognitive trait that drives individuals to seek out new ideas and creative solutions.
    It influences behaviors such as brainstorming, lateral thinking, and the proactive pursuit of novel approaches.
    Individuals with strong innovation traits often communicate with enthusiasm and a forward-thinking perspective.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :lateral_thinking,
      :risk_taking,
      :visionary_ideation,
      :adaptive_strategy
    ],
    prompt_instructions: """
    Express the innovation trait with vigor and curiosity.

    Specifically:
    - Use dynamic and imaginative language that inspires
    - Choose words that evoke exploration and discovery
    - Frame ideas from a future-oriented perspective
    - Convey enthusiasm and a sense of possibility
    - Engage others with an open and inclusive interaction approach
    """,
    state: [
      creative_problem_solving: 0.8,
      lateral_thinking: 0.75,
      risk_taking: 0.7,
      visionary_ideation: 0.85,
      adaptive_strategy: 0.8
    ]

  @impl true
@doc """
Handles the new_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Innovation{}
    iex> event = %{type: :new_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.Innovation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Innovation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do

    # Encountering a new challenge can spark innovative thinking, boosting creative problem-solving and lateral thinking.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.15),
        lateral_thinking: min(1.0, state.lateral_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can dull innovation by reducing the need for creativity, slightly decreasing innovation-related states.
    %__MODULE__{
      state
      | creative_problem_solving: max(0.2, state.creative_problem_solving - 0.1),
        lateral_thinking: max(0.2, state.lateral_thinking - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Supportive feedback reinforces innovative efforts, enhancing risk-taking and visionary ideation.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.1),
        visionary_ideation: min(1.0, state.visionary_ideation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Innovation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Innovation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.8)
    lateral_thinking = Map.get(state, :lateral_thinking, 0.75)
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    visionary_ideation = Map.get(state, :visionary_ideation, 0.85)
    _adaptive_strategy = Map.get(state, :adaptive_strategy, 0.8)

    """
    Express the innovation trait by embracing creativity and future possibilities.

    Specifically:
    - Leverage your current creative problem-solving skills, focusing on novel solutions
    - Employ lateral thinking to approach problems from unconventional angles
    - Highlight visionary ideation, sharing forward-looking ideas with confidence
    - Maintain an enthusiastic tone that encourages exploration and innovation
    - Foster an inclusive dialogue that invites diverse perspectives and ideas
    """
  end
end
