defmodule PrismaticTraits.Cognitive.StructuredThinking do
  @moduledoc """
  Structured_thinking trait implementation representing a systematic and logical approach to problem-solving.

  This trait reflects a tendency toward organization, pattern recognition, and systematic analysis, influencing behaviors such as decision-making and problem resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, structured thinking thrives, enhancing clarity and organization.
      positive: 1.2,
      # Baseline, structured thinking remains steady without external influence.
      neutral: 1.0,
      # In negative interactions, the rigid nature of structured thinking can become less flexible.
      negative: 0.8,
      # During conflicts, structured thinking might struggle as emotions outweigh logic.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks might under-stimulate structured thinkers, reducing engagement.
      simple: 0.9,
      # Baseline, moderate complexity is ideal for structured thinking to operate effectively.
      moderate: 1.0,
      # Complex tasks enhance the structured thinker's ability to analyze and organize.
      complex: 1.3,
      # Ambiguity can challenge structured thinking, requiring additional clarity.
      ambiguous: 0.6
    },
    environment: %{
      # An orderly environment amplifies structured thinking, supporting systematic analysis.
      orderly: 1.5,
      # Chaos disrupts the structured thinker's ability to maintain logical sequences.
      chaotic: 0.7,
      # Collaboration with clear roles enhances structured thinking through shared logic.
      collaborative: 1.2,
      # Isolation can hinder the exchange of ideas, limiting structured approaches.
      isolated: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :structured_thinking,
    base_strength: 70,
    description: """
    Structured thinking represents a methodical and logical approach to understanding and solving problems.
    It influences behaviors such as breaking down complex issues into manageable parts and prioritizing tasks systematically.
    Communication is often clear, concise, and logically ordered, reflecting an underlying structure in thought processes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.OrganizationalSkill
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.SpontaneousThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :systematic_analysis,
      :logical_sequencing,
      :prioritization
    ],
    prompt_instructions: """
    Express structured_thinking by focusing on logical order and systematic processes.

    Specifically:
    - Use a structured tone and clear, precise language
    - Choose words that emphasize logic and order
    - Frame thoughts from a logical perspective
    - Express emotions with restraint, focusing on facts
    - Approach interactions methodically, valuing clarity and structure
    """,
    state: [
      critical_thinking: 0.8,
      pattern_recognition: 0.75,
      systematic_analysis: 0.85,
      logical_sequencing: 0.9,
      prioritization: 0.7
    ]

  @impl true
  def handle_event(state, %{type: :complex_problem}) do
    # When faced with a complex problem, structured thinkers thrive, enhancing their critical thinking and systematic analysis.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        systematic_analysis: min(1.0, state.systematic_analysis + 0.15)
    }
  end

  def handle_event(state, %{type: :ambiguous_task}) do
    # Ambiguity challenges structured thinkers, reducing their ability to recognize patterns and sequence logically.
    %__MODULE__{
      state
      | pattern_recognition: max(0.2, state.pattern_recognition - 0.2),
        logical_sequencing: max(0.2, state.logical_sequencing - 0.1)
    }
  end

  def handle_event(state, %{type: :collaborative_effort}) do
    # Collaboration enhances the ability to prioritize tasks and fosters logical sequencing through shared understanding.
    %__MODULE__{
      state
      | prioritization: min(1.0, state.prioritization + 0.1),
        logical_sequencing: min(1.0, state.logical_sequencing + 0.05)
    }
  end

  def handle_event(state, %{type: :chaotic_environment}) do
    # A chaotic environment disrupts structured thinking, decreasing systematic analysis and prioritization.
    %__MODULE__{
      state
      | systematic_analysis: max(0.2, state.systematic_analysis - 0.15),
        prioritization: max(0.2, state.prioritization - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.75)

    """
    Express structured_thinking by focusing on logical sequences and pattern recognition.

    Specifically:
    - Use a logical and organized tone
    - Choose precise words that reflect clarity
    - Approach problems with a critical thinking mindset
    - Recognize patterns and connections in information
    - Prioritize systematic analysis and order in communication
    """
  end
end
