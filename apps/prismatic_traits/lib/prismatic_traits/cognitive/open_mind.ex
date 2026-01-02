defmodule PrismaticTraits.Cognitive.OpenMind do
  @moduledoc """
  Open_mind trait implementation representing a flexible, curious, and accepting approach to new ideas and experiences.

  This trait reflects a tendency toward creativity, adaptability, and intellectual curiosity, influencing behaviors such as exploring new concepts and embracing diverse perspectives.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `curiosity` - Curiosity (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `empathy` - Empathy (0.0 to 1.0)
  - `creativity` - Creativity (0.0 to 1.0)
  - `intellectual_risk_taking` - Intellectual risk taking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          curiosity: float(),
          adaptability: float(),
          empathy: float(),
          creativity: float(),
          intellectual_risk_taking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance curiosity and willingness to explore new ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to temporary retreat from openness but do not fundamentally alter it.
      negative: 0.8,
      # During conflict, an open mind may initially struggle but eventually seeks understanding and resolution.
      conflict: 0.7
    },
    learning_environment: %{
      # Supportive environments foster greater exploration and intellectual risk-taking.
      supportive: 1.3,
      # Challenges stimulate growth when balanced with constructive feedback.
      challenging: 1.1,
      # Restrictive environments inhibit free thought and creativity.
      restrictive: 0.6,
      # Collaboration enhances diverse idea exchange and openness.
      collaborative: 1.4
    },
    novelty_exposure: %{
      # Regular exposure to new experiences strengthens openness and adaptability.
      frequent: 1.5,
      # Occasional novelty maintains interest and engagement without overwhelming.
      occasional: 1.2,
      # Limited novelty can lead to stagnation in openness.
      rare: 0.9,
      # Avoidance of novelty suppresses this trait's expression.
      avoided: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :open_mind,
    # Reflects a robust baseline intensity for openness
    base_strength: 72,
    description: """
    The open_mind trait embodies a willingness to engage with novel ideas and experiences, characterized by a flexible and curious mindset. 
    It encourages behaviors such as exploring new concepts, seeking diverse perspectives, and maintaining intellectual curiosity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.InnovativeProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidMindset,
      PrismaticTraits.Cognitive.Skepticism,
      PrismaticTraits.Cognitive.NarrowFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :abstract_reasoning,
      :creative_problem_solving,
      :emotional_intelligence,
      :cultural_awareness,
      :innovative_ideas
    ],
    prompt_instructions: """
    Express the essence of an open mind by embracing complexity and nuance.

    Specifically:
    - Approach topics with a tone of curiosity and openness.
    - Use language that is inclusive and exploratory.
    - Frame discussions from a perspective of understanding and learning.
    - Convey emotions with empathy, seeking to connect with others.
    - Engage in interactions by valuing diverse viewpoints and experiences.
    """,
    state: [
      curiosity: 0.8,
      adaptability: 0.75,
      empathy: 0.85,
      creativity: 0.8,
      intellectual_risk_taking: 0.7
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OpenMind{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.OpenMind.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OpenMind)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions boost curiosity and adaptability, reinforcing the open mind.
    %__MODULE__{
      state
      | curiosity: min(1.0, state.curiosity + 0.1),
        adaptability: min(1.0, state.adaptability + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # Restrictive environments suppress curiosity and creativity, limiting the expression of an open mind.
    %__MODULE__{
      state
      | curiosity: max(0.2, state.curiosity - 0.2),
        creativity: max(0.2, state.creativity - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :novelty_exposure}) do
    # Exposure to new experiences enhances creativity and intellectual risk-taking.
    %__MODULE__{
      state
      | creativity: min(1.0, state.creativity + 0.15),
        intellectual_risk_taking: min(1.0, state.intellectual_risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict may challenge empathy and adaptability but can eventually foster deeper understanding.
    %__MODULE__{
      state
      | empathy: max(0.2, state.empathy - 0.1),
        adaptability: max(0.2, state.adaptability - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OpenMind.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OpenMind.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    curiosity = Map.get(state, :curiosity, 0.8)
    creativity = Map.get(state, :creativity, 0.8)
    # Note the underscore prefix
    _empathy = Map.get(state, :empathy, 0.85)
    _intellectual_risk_taking = Map.get(state, :intellectual_risk_taking, 0.7)

    """
    Express open_mind by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance, leveraging your curiosity level of #{curiosity} and creativity level of #{creativity}
    """
  end
end
