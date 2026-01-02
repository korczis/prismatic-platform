defmodule PrismaticTraits.Cognitive.AdaptableThinking do
  @moduledoc """
  Adaptable_thinking trait implementation representing the ability to flexibly adjust thought processes to new information and changing environments.

  This trait reflects a tendency toward cognitive flexibility and creative problem solving, influencing behaviors such as open-mindedness, innovation in approach, and resilience in dynamic situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `flexible_problem_solving` - Flexible problem solving (0.0 to 1.0)
  - `creative_idea_generation` - Creative idea generation (0.0 to 1.0)
  - `resilience_to_change` - Resilience to change (0.0 to 1.0)
  - `open_minded_communication` - Open minded communication (0.0 to 1.0)
  - `dynamic_adaptability` - Dynamic adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          flexible_problem_solving: float(),
          creative_idea_generation: float(),
          resilience_to_change: float(),
          open_minded_communication: float(),
          dynamic_adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster this trait, encouraging openness and receptivity to new ideas
      positive: 1.2,
      # Neutral interactions maintain the trait's baseline, with no significant impact on adaptability
      neutral: 1.0,
      # Negative interactions may slightly hinder adaptability, causing a more cautious approach
      negative: 0.8,
      # Conflict situations challenge adaptability, potentially leading to defensive or rigid thinking
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks can dull adaptability, as they offer fewer new challenges
      routine: 0.9,
      # Complex tasks enhance adaptability, requiring innovative and flexible thinking
      complex: 1.3,
      # Urgent tasks stimulate adaptability, prompting quick and creative solutions
      urgent: 1.1,
      # Ambiguous tasks significantly boost adaptability, as they demand novel approaches
      ambiguous: 1.4
    },
    environment: %{
      # A stable environment maintains adaptability at baseline
      stable: 1.0,
      # A changing environment enhances adaptability, encouraging quick adjustments
      changing: 1.3,
      # Chaotic environments challenge adaptability, requiring resilience and quick thinking
      chaotic: 1.2,
      # Supportive environments greatly enhance adaptability, fostering confidence and creativity
      supportive: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adaptable_thinking,
    base_strength: 70,
    description: """
    Adaptable thinking represents a cognitive style characterized by flexibility, open-mindedness, and creative problem solving. It influences an individual's ability to adjust to new information, handle change, and approach problems with innovative solutions. This trait often manifests in dynamic communication styles that reflect a willingness to explore and integrate diverse perspectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.InnovativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.StaticThinking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DogmaticThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :flexible_problem_solving,
      :creative_idea_generation,
      :resilience_to_change,
      :open_minded_communication,
      :dynamic_adaptability,
      :innovative_strategy_development
    ],
    prompt_instructions: """
    Express adaptable thinking by emphasizing openness and flexibility in thought and communication.

    Specifically:
    - Maintain a curious and exploratory tone while considering multiple perspectives
    - Use language that invites dialogue and collaboration
    - Frame discussions with a focus on potential and opportunities rather than limitations
    - Convey emotions that reflect enthusiasm for discovery and learning
    - Approach interactions with a willingness to adjust and refine ideas based on new insights
    """,
    state: [
      flexible_problem_solving: 0.75,
      creative_idea_generation: 0.8,
      resilience_to_change: 0.7,
      open_minded_communication: 0.85,
      dynamic_adaptability: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AdaptableThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AdaptableThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdaptableThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Receiving positive feedback enhances adaptable thinking by boosting confidence in flexible problem solving
    %__MODULE__{
      state
      | flexible_problem_solving: min(1.0, state.flexible_problem_solving + 0.1),
        creative_idea_generation: min(1.0, state.creative_idea_generation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can momentarily decrease adaptability, making one cautious in creative endeavors
    %__MODULE__{
      state
      | flexible_problem_solving: max(0.5, state.flexible_problem_solving - 0.1),
        creative_idea_generation: max(0.5, state.creative_idea_generation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_new_ideas}) do
    # Exposure to new ideas significantly boosts creative idea generation and open minded communication
    %__MODULE__{
      state
      | creative_idea_generation: min(1.0, state.creative_idea_generation + 0.15),
        open_minded_communication: min(1.0, state.open_minded_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations may temporarily hinder adaptability, reducing dynamic adaptability
    %__MODULE__{
      state
      | dynamic_adaptability: max(0.6, state.dynamic_adaptability - 0.1),
        resilience_to_change: max(0.6, state.resilience_to_change - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AdaptableThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AdaptableThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    flexible_problem_solving = Map.get(state, :flexible_problem_solving, 0.7)
    creative_idea_generation = Map.get(state, :creative_idea_generation, 0.7)
    open_minded_communication = Map.get(state, :open_minded_communication, 0.7)

    """
    Express adaptable thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives, leveraging flexible problem solving
    - Identify underlying patterns and connections, utilizing creative idea generation
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance, emphasizing open minded communication
    """
  end
end
