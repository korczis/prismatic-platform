defmodule PrismaticTraits.Cognitive.AdaptiveMindset do
  @moduledoc """
  Adaptive_mindset trait implementation representing a dynamic approach to learning and adapting to new situations.

  This trait reflects a tendency toward flexibility, open-mindedness, and resilience, and influences how individuals respond to change, challenges, and learning opportunities.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `learning_agility` - Learning agility (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `innovative_thinking` - Innovative thinking (0.0 to 1.0)
  - `cultural_adaptability` - Cultural adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          learning_agility: float(),
          emotional_resilience: float(),
          innovative_thinking: float(),
          cultural_adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, individuals with an adaptive mindset thrive by integrating new insights and perspectives.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # A negative interaction may cause temporary hesitation, but the adaptive mindset aids in recovery and reflection.
      negative: 0.8,
      # During conflict, this trait may struggle, but it seeks to find a resolution and learn from differing viewpoints.
      conflict: 0.7
    },
    environmental_change: %{
      # Baseline response to a stable environment.
      stable: 1.0,
      # In a dynamic environment, this trait is stimulated, enhancing creativity and problem-solving.
      dynamic: 1.3,
      # Uncertainty can be challenging, yet it encourages adaptability and flexible thinking.
      uncertain: 0.9,
      # In chaos, the trait's effectiveness may decrease, but it strives to restore order and understanding.
      chaotic: 0.6
    },
    learning_context: %{
      # Baseline efficacy in structured learning environments.
      structured: 1.0,
      # Thrives in exploratory settings, encouraging curiosity and innovative thinking.
      exploratory: 1.4,
      # Restrictive contexts limit the trait's potential, but it works to find freedom and new paths.
      restrictive: 0.7,
      # Collaborative environments amplify adaptability through shared knowledge and perspectives.
      collaborative: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adaptive_mindset,
    # Reflects a strong but balanced baseline intensity for adaptability
    base_strength: 70,
    description: """
    The adaptive mindset embodies a person's ability to adjust their thinking and behavior in response to new information and changing circumstances.
    It influences behaviors such as embracing change, learning from diverse experiences, and maintaining flexibility in problem-solving and decision-making.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMind,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Social.CollaborativeSpirit
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.DogmaticBeliefs,
      PrismaticTraits.Cognitive.ConservativeApproach,
      PrismaticTraits.Social.ConflictAvoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :learning_agility,
      :emotional_resilience,
      :innovative_thinking,
      :cultural_adaptability
    ],
    prompt_instructions: """
    Express the adaptive mindset by embracing flexibility and openness to new experiences.

    Specifically:
    - Use an optimistic and exploratory tone
    - Incorporate inclusive and diverse language
    - Frame situations as opportunities for growth and learning
    - Exhibit emotional resilience in the face of challenges
    - Approach interactions with curiosity and openness
    """,
    state: [
      problem_solving: 0.75,
      learning_agility: 0.8,
      emotional_resilience: 0.7,
      innovative_thinking: 0.85,
      cultural_adaptability: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AdaptiveMindset{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AdaptiveMindset.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdaptiveMindset)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the adaptive mindset by reinforcing flexible and open behaviors.
    %__MODULE__{
      state
      | learning_agility: min(1.0, state.learning_agility + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenge_faced}) do
    # Facing a challenge can stimulate innovative thinking and problem-solving, despite initial stress.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        innovative_thinking: min(1.0, state.innovative_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cultural_exposure}) do
    # Exposure to new cultures enhances cultural adaptability and broadens perspectives.
    %__MODULE__{
      state
      | cultural_adaptability: min(1.0, state.cultural_adaptability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_experienced}) do
    # Experiencing a setback might initially decrease resilience but can be a learning opportunity.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveMindset.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveMindset.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.75)
    learning_agility = Map.get(state, :learning_agility, 0.8)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.7)
    _innovative_thinking = Map.get(state, :innovative_thinking, 0.85)
    _cultural_adaptability = Map.get(state, :cultural_adaptability, 0.65)

    """
    Embrace an adaptive mindset by focusing on growth and flexibility.

    Specifically:
    - Strengthen problem-solving by considering diverse solutions and strategies
    - Enhance learning agility by welcoming new information and adapting quickly
    - Use inclusive language to create an open and welcoming environment
    - Approach challenges with a resilient and optimistic attitude
    - Foster innovation by exploring unconventional ideas and perspectives
    """
  end
end
