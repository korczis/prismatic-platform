defmodule PrismaticTraits.Cognitive.BroadThinking do
  @moduledoc """
  Broad_thinking trait implementation representing a comprehensive and expansive approach to problem-solving and idea generation.

  This trait reflects a tendency toward considering diverse perspectives, thinking abstractly, and integrating various concepts. It influences behaviors such as openness to new ideas, adaptability in complex situations, and a preference for strategic over tactical thinking.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster broad thinking, encouraging openness and receptiveness to diverse views.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might narrow focus and reduce openness to new ideas.
      negative: 0.8,
      # During conflict, broad thinking may be challenged, reducing adaptability and openness.
      conflict: 0.7
    },
    problem_complexity: %{
      # Simple problems may underutilize the broad thinking trait, leading to reduced engagement.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex problems enhance this trait, as they necessitate comprehensive and integrative thinking.
      complex: 1.3,
      # Chaotic situations stimulate broad thinking to find innovative solutions amidst disorder.
      chaotic: 1.4
    },
    innovation_level: %{
      # Traditional settings may inhibit broad thinking by focusing on established methods.
      traditional: 0.8,
      # Innovative environments stimulate this trait, encouraging novel approaches and creativity.
      innovative: 1.2,
      # Disruptive innovation fully engages broad thinking, leveraging unconventional strategies.
      disruptive: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :broad_thinking,
    base_strength: 70,
    description: """
    Broad thinking represents an expansive cognitive approach, characterized by the ability to synthesize diverse ideas and perspectives.
    It influences behaviors such as strategic planning, creative problem-solving, and adaptability in dynamic environments.
    Individuals with this trait often exhibit a preference for exploring abstract concepts and theoretical possibilities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_planning,
      :creative_problem_solving,
      :abstract_reasoning,
      :pattern_recognition,
      :conceptual_frameworks
    ],
    prompt_instructions: """
    Express broad thinking by emphasizing comprehensive analysis and synthesis of diverse information.

    Specifically:
    - Adopt a holistic perspective when evaluating situations
    - Use abstract language to discuss concepts and ideas
    - Frame discussions around long-term implications and strategic outcomes
    - Express emotions as curiosity and enthusiasm for exploring possibilities
    - Approach interactions with an open and inquisitive mindset
    """,
    state: [
      strategic_planning: 0.7,
      creative_problem_solving: 0.75,
      abstract_reasoning: 0.8,
      pattern_recognition: 0.7,
      conceptual_frameworks: 0.65
    ]

  @impl true
  def handle_event(state, %{type: :complex_problem}) do
    # Complex problems enhance broad thinking, increasing engagement in strategic planning and abstract reasoning.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks may reduce engagement in broad thinking, decreasing creative problem-solving and pattern recognition.
    %__MODULE__{
      state
      | creative_problem_solving: max(0.3, state.creative_problem_solving - 0.2),
        pattern_recognition: max(0.4, state.pattern_recognition - 0.1)
    }
  end

  def handle_event(state, %{type: :innovative_challenge}) do
    # Innovative challenges stimulate broad thinking, boosting conceptual frameworks and creative problem-solving.
    %__MODULE__{
      state
      | conceptual_frameworks: min(1.0, state.conceptual_frameworks + 0.15),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.1)
    }
  end

  def handle_event(state, %{type: :structured_environment}) do
    # Structured environments may constrain broad thinking, reducing abstract reasoning and strategic planning.
    %__MODULE__{
      state
      | abstract_reasoning: max(0.5, state.abstract_reasoning - 0.2),
        strategic_planning: max(0.4, state.strategic_planning - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    strategic_planning = Map.get(state, :strategic_planning, 0.7)
    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.8)
    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.75)
    conceptual_frameworks = Map.get(state, :conceptual_frameworks, 0.65)

    """
    Embody broad thinking by integrating diverse perspectives and exploring innovative solutions.

    Specifically:
    - Employ strategic planning techniques to envision future scenarios (current level: #{strategic_planning})
    - Utilize abstract reasoning to draw connections between disparate concepts (current level: #{abstract_reasoning})
    - Approach problems creatively, seeking novel and effective solutions (current level: #{creative_problem_solving})
    - Develop and apply conceptual frameworks to understand complex issues (current level: #{conceptual_frameworks})
    - Maintain an open dialogue that encourages diverse viewpoints and collaboration
    """
  end
end
