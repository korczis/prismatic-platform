defmodule PrismaticTraits.Cognitive.IntuitionDriven do
  @moduledoc """
  Intuition_driven trait implementation representing a natural inclination towards relying on instinct and gut feelings.

  This trait reflects a tendency toward perceiving subtle patterns and influences decision-making, often leading to innovative and unconventional solutions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `emotional_intelligence` - Emotional intelligence (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_recognition: float(),
          abstract_reasoning: float(),
          risk_taking: float(),
          emotional_intelligence: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, intuition is bolstered, leading to creative insights.
      positive: 1.2,
      # Baseline, where intuition operates at a normal level without external influence.
      neutral: 1.0,
      # Negative interactions may cloud intuitive judgment, reducing its effectiveness.
      negative: 0.8,
      # During conflict, intuition may be suppressed due to stress and defensive reactions.
      conflict: 0.7
    },
    decision_environment: %{
      # A stable environment allows intuition to flourish, enhancing decision-making.
      stable: 1.1,
      # Chaos might disrupt intuitive clarity, creating a slight reduction in effectiveness.
      chaotic: 0.9,
      # Under high pressure, intuition may be hindered by stress and urgency.
      high_pressure: 0.85,
      # Neutral environment where intuition is unaffected by external pressure.
      low_pressure: 1.0
    },
    information_availability: %{
      # Abundance of information can either aid or overwhelm intuitive processing.
      abundant: 1.0,
      # Limited information often enhances intuition, forcing reliance on gut feelings.
      limited: 1.3,
      # Conflicting data may confuse intuition and lead to indecision or errors.
      conflicting: 0.75,
      # Clear, concise information supports intuitive leaps and insights.
      clear: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :intuition_driven,
    # Reflects a strong baseline intensity for intuitive processing.
    base_strength: 70,
    description: """
    The IntuitionDriven trait embodies a reliance on instinctual understanding and the ability to perceive patterns that are not immediately obvious. It influences behaviors such as innovative problem-solving and a preference for abstract thinking over concrete data. Communication styles might include metaphorical language and an emphasis on conceptual frameworks.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.AdaptiveLearning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.LogicalReasoning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :abstract_reasoning,
      :risk_taking,
      :emotional_intelligence,
      :problem_solving
    ],
    prompt_instructions: """
    Express the IntuitionDriven trait by emphasizing instinctual and abstract insights.

    Specifically:
    - Use an imaginative and metaphorical tone.
    - Choose language that suggests connections and possibilities.
    - Frame ideas from an intuitive perspective, focusing on potential rather than certainty.
    - Convey emotions with subtlety and depth.
    - Approach interactions with openness to new ideas and an emphasis on understanding underlying motives.
    """,
    state: [
      pattern_recognition: 0.85,
      abstract_reasoning: 0.9,
      risk_taking: 0.75,
      emotional_intelligence: 0.8,
      problem_solving: 0.8
    ]

  @impl true
@doc """
Handles the creative_inspiration event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.IntuitionDriven{}
    iex> event = %{type: :creative_inspiration}
    iex> updated_state = PrismaticTraits.Cognitive.IntuitionDriven.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.IntuitionDriven)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_inspiration}) do

    # A burst of creative inspiration enhances the intuitive ability to recognize patterns and abstract reasoning.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations may hinder risk-taking and emotional intelligence, impacting intuitive decision-making.
    %__MODULE__{
      state
      | risk_taking: max(0.5, state.risk_taking - 0.15),
        emotional_intelligence: max(0.6, state.emotional_intelligence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :knowledge_gain}) do
    # Gaining new knowledge supports problem-solving and enhances abstract reasoning by adding to the intuitive toolkit.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        abstract_reasoning: min(1.0, state.abstract_reasoning + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # Conflict encounters can reduce emotional intelligence and hinder problem-solving by creating distractions.
    %__MODULE__{
      state
      | emotional_intelligence: max(0.5, state.emotional_intelligence - 0.2),
        problem_solving: max(0.6, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.IntuitionDriven.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.IntuitionDriven.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_recognition = Map.get(state, :pattern_recognition, 0.8)
    _abstract_reasoning = Map.get(state, :abstract_reasoning, 0.8)
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    _emotional_intelligence = Map.get(state, :emotional_intelligence, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Express intuition_driven by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives, given a pattern_recognition of #{pattern_recognition}.
    - Identify underlying patterns and connections.
    - Consider theoretical possibilities beyond concrete examples.
    - Explore conceptual frameworks and mental models.
    - Communicate ideas with clarity and nuance.
    """
  end
end
