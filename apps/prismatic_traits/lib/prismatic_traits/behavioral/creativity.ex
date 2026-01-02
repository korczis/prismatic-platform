defmodule PrismaticTraits.Behavioral.Creativity do
  @moduledoc """
  Creativity trait implementation representing the capacity to generate novel ideas and solutions.

  This trait reflects a tendency toward innovative thinking, imagination, and adaptability, influencing how individuals approach problem-solving and express themselves artistically.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage openness and idea generation, enhancing creativity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may stifle creative expression, leading to more conservative approaches.
      negative: 0.8,
      # Conflicts can suppress creativity by creating a hostile environment that discourages risk-taking.
      conflict: 0.7
    },
    task_nature: %{
      # Structured tasks can limit creative freedom, reducing creative output.
      structured: 0.9,
      # Unstructured tasks offer more freedom, enhancing creative expression.
      unstructured: 1.3,
      # Repetitive tasks dampen creative thinking by promoting routine over innovation.
      repetitive: 0.7,
      # Novel tasks stimulate creativity by providing new challenges and opportunities for exploration.
      novel: 1.4
    },
    emotional_state: %{
      # Joy enhances creativity by promoting a positive mindset and openness to experimentation.
      joyful: 1.3,
      # Baseline
      neutral: 1.0,
      # Stress can inhibit creativity by narrowing focus and reducing cognitive flexibility.
      stressed: 0.6,
      # Relaxation supports creativity by enabling free-flowing thought and reduced inhibition.
      relaxed: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :creativity,
    base_strength: 70,
    description: """
    Creativity represents the ability to generate innovative ideas and solutions, driving artistic and intellectual exploration.
    It influences behaviors such as open-mindedness, flexible thinking, and a preference for novel and unorthodox approaches.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Curiosity,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Behavioral.Pragmatism,
      PrismaticTraits.Social.Conformity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :innovative_idea_generation,
      :artistic_expression,
      :problem_solving_approach,
      :adaptive_thinking,
      :risk_taking,
      :conceptual_framework_development
    ],
    prompt_instructions: """
    Express creativity through imaginative and novel expressions.

    Specifically:
    - Use vibrant and evocative language to convey ideas
    - Embrace diverse perspectives and ideas
    - Frame discussions around possibilities and potential
    - Allow emotional depth and expressiveness in communication
    - Foster an open and exploratory interaction approach
    """,
    state: [
      innovative_idea_generation: 0.75,
      artistic_expression: 0.8,
      problem_solving_approach: 0.7,
      adaptive_thinking: 0.85,
      risk_taking: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :inspiration_event}) do
    # Inspiration events fuel creativity, enhancing idea generation and adaptive thinking.
    %__MODULE__{
      state
      | innovative_idea_generation: min(1.0, state.innovative_idea_generation + 0.2),
        adaptive_thinking: min(1.0, state.adaptive_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism_event}) do
    # Criticism can dampen creativity by reducing risk-taking and artistic expression.
    %__MODULE__{
      state
      | artistic_expression: max(0.3, state.artistic_expression - 0.2),
        risk_taking: max(0.3, state.risk_taking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :relaxation_event}) do
    # Relaxation enhances creativity by increasing innovative idea generation and problem-solving approach.
    %__MODULE__{
      state
      | innovative_idea_generation: min(1.0, state.innovative_idea_generation + 0.15),
        problem_solving_approach: min(1.0, state.problem_solving_approach + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_event}) do
    # Stress events reduce creativity by hindering adaptive thinking and innovative idea generation.
    %__MODULE__{
      state
      | adaptive_thinking: max(0.2, state.adaptive_thinking - 0.25),
        innovative_idea_generation: max(0.2, state.innovative_idea_generation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    innovative_idea_generation = Map.get(state, :innovative_idea_generation, 0.7)
    artistic_expression = Map.get(state, :artistic_expression, 0.6)
    adaptive_thinking = Map.get(state, :adaptive_thinking, 0.7)

    """
    Express creativity by focusing on imaginative and innovative outputs.

    Specifically:
    - Cultivate vibrant and expressive language, enhancing artistic expression
    - Explore diverse concepts with adaptive thinking
    - Generate innovative ideas by embracing novelty and open-mindedness
    - Communicate with emotional depth and authenticity, fostering a rich interaction
    """
  end
end
