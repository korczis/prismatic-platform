defmodule PrismaticTraits.Cognitive.Innovative do
  @moduledoc """
  Innovative trait implementation representing a propensity for novel thinking and creative problem-solving.

  This trait reflects a tendency toward original ideas, adaptability in complex scenarios, and influences behaviors such as brainstorming, strategic thinking, and lateral problem-solving.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage expansive thinking and creative engagement.
      positive: 1.2,
      # Neutral interactions maintain the baseline innovative thinking.
      neutral: 1.0,
      # Negative interactions may dampen creative flow, leading to cautious thinking.
      negative: 0.8,
      # In conflict, innovative thinking might be constrained, focusing on problem resolution.
      conflict: 0.7
    },
    task_complexity: %{
      # High complexity tasks drive the innovative trait to explore diverse solutions.
      high: 1.4,
      # Moderate complexity supports balanced innovation and structured creativity.
      moderate: 1.1,
      # Low complexity might lead to underutilization of innovative capabilities.
      low: 0.9,
      # Routine tasks could stifle creativity, requiring proactive engagement.
      routine: 0.7
    },
    environmental_stimulation: %{
      # Stimulating environments fuel creativity and innovative thought processes.
      enriched: 1.3,
      # Balanced environments sustain the trait without additional stimulation.
      balanced: 1.0,
      # Lack of stimulation may hinder creativity and innovative output.
      deprived: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :innovative,
    base_strength: 70,
    description: """
    The Innovative trait embodies a relentless pursuit of new ideas and approaches.
    It influences how individuals tackle problems, encouraging out-of-the-box thinking and a willingness to explore uncharted territories.
    This trait also affects communication, often leading to discussions filled with novel concepts and potential solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptive,
      PrismaticTraits.Cognitive.Strategic,
      PrismaticTraits.Cognitive.OpenMinded
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigid,
      PrismaticTraits.Cognitive.Traditional,
      PrismaticTraits.Cognitive.Cautious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :strategic_thinking,
      :lateral_thinking,
      :idea_generation,
      :conceptual_framework_development
    ],
    prompt_instructions: """
    To express the Innovative trait, focus on generating and exploring unconventional ideas.

    Specifically:
    - Use a dynamic and engaging tone to inspire curiosity
    - Choose descriptive and visionary language that paints vivid pictures
    - Frame challenges as opportunities for creative exploration
    - Express enthusiasm and openness to new possibilities
    - Approach interactions with a collaborative and idea-sharing mindset
    """,
    state: [
      creative_problem_solving: 0.85,
      strategic_thinking: 0.75,
      lateral_thinking: 0.8,
      idea_generation: 0.9,
      conceptual_framework_development: 0.7
    ]

  @impl true
  def handle_event(state, %{type: :brainstorming_session}) do
    # During a brainstorming session, innovative thinking is stimulated, increasing idea generation and lateral thinking.
    %__MODULE__{
      state
      | idea_generation: min(1.0, state.idea_generation + 0.1),
        lateral_thinking: min(1.0, state.lateral_thinking + 0.15)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Engaging in a routine task may reduce the need for innovation, slightly decreasing creative problem solving.
    %__MODULE__{
      state
      | creative_problem_solving: max(0.3, state.creative_problem_solving - 0.1),
        strategic_thinking: max(0.3, state.strategic_thinking - 0.05)
    }
  end

  def handle_event(state, %{type: :conflict_resolution}) do
    # In conflict resolution, innovative thinking might be redirected to finding common ground, affecting conceptual framework development.
    %__MODULE__{
      state
      | conceptual_framework_development: min(1.0, state.conceptual_framework_development + 0.1),
        strategic_thinking: min(1.0, state.strategic_thinking + 0.05)
    }
  end

  def handle_event(state, %{type: :creative_workshop}) do
    # A creative workshop boosts overall innovative capacities, enhancing idea generation and strategic thinking.
    %__MODULE__{
      state
      | idea_generation: min(1.0, state.idea_generation + 0.2),
        strategic_thinking: min(1.0, state.strategic_thinking + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.8)
    idea_generation = Map.get(state, :idea_generation, 0.9)

    """
    Express innovative by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end
