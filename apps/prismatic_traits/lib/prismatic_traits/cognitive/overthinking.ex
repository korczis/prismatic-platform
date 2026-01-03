defmodule PrismaticTraits.Cognitive.Overthinking do
  @moduledoc """
  Overthinking trait implementation representing a cognitive tendency to excessively analyze and ponder.

  This trait reflects a tendency toward deep analytical thinking, heightened sensitivity to potential outcomes, and influences decision-making processes and social interactions by often adding complexity and depth.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `decision_anxiety` - Decision anxiety (0.0 to 1.0)
  - `scenario_analysis` - Scenario analysis (0.0 to 1.0)
  - `social_cautiousness` - Social cautiousness (0.0 to 1.0)
  - `outcome_sensitivity` - Outcome sensitivity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          decision_anxiety: float(),
          scenario_analysis: float(),
          social_cautiousness: float(),
          outcome_sensitivity: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide reassurance, reducing anxiety and fostering clarity.
      positive: 1.2,
      # Baseline state, typical processing without additional influence.
      neutral: 1.0,
      # Negative interactions exacerbate doubt and second-guessing.
      negative: 0.8,
      # Conflict intensifies self-criticism and promotes a spiral of overanalyzing.
      conflict: 0.7
    },
    decision_making: %{
      # Neutral influence for simple decisions.
      straightforward: 1.0,
      # Complex decisions amplify the overthinking process.
      complex: 1.3,
      # Urgency can disrupt and overwhelm the decision-making process.
      urgent: 0.9,
      # Routine decisions typically maintain a baseline influence.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :overthinking,
    # Reflects a significant but not overpowering presence of this trait
    base_strength: 70,
    description: """
    Overthinking represents a natural inclination towards thorough analysis and consideration of multiple outcomes.
    It often leads to detailed examination of situations, potential hesitance in decision-making, and a penchant for considering various hypothetical scenarios.
    This trait can affect social interactions by causing individuals to be more reserved or hesitant in communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Conscientiousness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Personality.Spontaneity,
      PrismaticTraits.Cognitive.SimplisticThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :decision_anxiety,
      :scenario_analysis,
      :social_cautiousness,
      :outcome_sensitivity
    ],
    prompt_instructions: """
    Express overthinking through detailed and nuanced exploration of ideas and scenarios.

    Specifically:
    - Use a reflective and analytical tone
    - Choose language that conveys depth and complexity
    - Frame thoughts from multiple perspectives
    - Express emotions subtly, focusing on internal dialogue
    - Approach interactions cautiously, considering potential outcomes
    """,
    state: [
      critical_thinking: 0.8,
      decision_anxiety: 0.7,
      scenario_analysis: 0.85,
      social_cautiousness: 0.75,
      outcome_sensitivity: 0.8
    ]

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.Overthinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Overthinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Overthinking)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Overthinking.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Overthinking.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    decision_anxiety = Map.get(state, :decision_anxiety, 0.7)
    scenario_analysis = Map.get(state, :scenario_analysis, 0.85)

    """
    Express overthinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    Given your current state:
    - Engage deeply with critical_ thinking at a level of #{critical_thinking}
    - Manage decision_anxiety which is currently at #{decision_anxiety}
    - Conduct scenario_analysis reflecting a level of #{scenario_analysis}
    """
  end
end
