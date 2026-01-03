defmodule PrismaticTraits.Cognitive.Reflection do
  @moduledoc """
  Reflection trait implementation representing a deep and contemplative cognitive process.

  This trait reflects a tendency toward introspection, abstract thinking, and thorough analysis, and influences behaviors such as thoughtful decision-making and a penchant for understanding complex concepts.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `conceptual_linking` - Conceptual linking (0.0 to 1.0)
  - `in_depth_analysis` - In depth analysis (0.0 to 1.0)
  - `thoughtful_communication` - Thoughtful communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_planning: float(),
          abstract_thinking: float(),
          conceptual_linking: float(),
          in_depth_analysis: float(),
          thoughtful_communication: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the trait's introspective and contemplative nature, encouraging deeper thought.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may disrupt reflective processes, leading to reduced contemplation.
      negative: 0.8,
      # During conflict, the trait may become overwhelmed, leading to decreased reflection.
      conflict: 0.7
    },
    emotional_state: %{
      # A calm state enhances the ability to reflect deeply and consider multiple perspectives.
      calm: 1.3,
      # Stress can significantly hinder reflection, as it distracts from thoughtful analysis.
      stressed: 0.6,
      # Curiosity drives the reflective process, promoting exploration and deeper understanding.
      curious: 1.4,
      # Anxiety may limit the focus necessary for effective reflection, reducing its effectiveness.
      anxious: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :reflection,
    # An appropriate value reflecting this trait's baseline intensity
    base_strength: 70,
    description: """
    The Reflection trait embodies a cognitive tendency toward deep thought and consideration of abstract concepts. 
    Individuals with a strong reflection trait often engage in thorough analysis and are adept at connecting disparate ideas.
    This trait influences behaviors such as strategic planning, creative problem-solving, and insightful communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalAnalysis,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Communicative.Clarity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Communicative.Abruptness,
      PrismaticTraits.Behavioral.ActionOrientation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_planning,
      :abstract_thinking,
      :conceptual_linking,
      :in_depth_analysis,
      :thoughtful_communication,
      :complex_problem_solving
    ],
    prompt_instructions: """
    Express reflection by focusing on abstract concepts and patterns.

    Specifically:
    - Maintain a contemplative and thoughtful tone, encouraging deep analysis.
    - Use precise and nuanced language to articulate complex ideas.
    - Frame discussions from a broad, multi-perspective view.
    - Engage emotionally by emphasizing understanding and insight.
    - Approach interactions with patience and openness to new ideas.
    """,
    state: [
      strategic_planning: 0.85,
      abstract_thinking: 0.9,
      conceptual_linking: 0.8,
      in_depth_analysis: 0.87,
      thoughtful_communication: 0.82
    ]

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.Reflection{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Reflection.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Reflection)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Reflection.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Reflection.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    abstract_thinking = Map.get(state, :abstract_thinking, 0.7)
    strategic_planning = Map.get(state, :strategic_planning, 0.65)
    _conceptual_linking = Map.get(state, :conceptual_linking, 0.6)

    """
    Express reflection by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives to enhance strategic planning, especially at a level of #{strategic_planning * 100}%.
    - Identify underlying patterns and connections to support abstract thinking, currently at #{abstract_thinking * 100}%.
    - Consider theoretical possibilities beyond concrete examples.
    - Explore conceptual frameworks and mental models.
    - Communicate ideas with clarity and nuance.
    """
  end
end
