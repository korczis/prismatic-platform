defmodule PrismaticTraits.Cognitive.ResilientAdaptation do
  @moduledoc """
  Resilient_adaptation trait implementation representing the ability to effectively adjust to changing circumstances and recover from setbacks.

  This trait reflects a tendency toward flexibility and persistence and influences how individuals respond to challenges, learn from experiences, and adapt their strategies in the face of adversity.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `learning_agility` - Learning agility (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          emotional_regulation: float(),
          learning_agility: float(),
          strategic_planning: float(),
          stress_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost resilience by reinforcing adaptive behaviors and providing supportive feedback.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may challenge adaptive capacity, requiring more effort to maintain resilience.
      negative: 0.8,
      # Conflict tests resilience by demanding quick adaptation and emotional regulation under stress.
      conflict: 0.7
    },
    environmental_change: %{
      # Stability provides a neutral ground for resilience.
      stable: 1.0,
      # Fluctuating environments enhance adaptive skills by offering continuous learning opportunities.
      fluctuating: 1.1,
      # Chaos requires heightened resilience to manage unpredictability and maintain focus.
      chaotic: 0.9,
      # Crisis situations severely test adaptation by demanding rapid and effective problem-solving under pressure.
      crisis: 0.6
    },
    feedback_nature: %{
      # Constructive feedback fosters growth and adaptability by providing clear paths for improvement.
      constructive: 1.3,
      # Ambiguity in feedback can confuse adaptive responses, requiring more cognitive effort to interpret.
      ambiguous: 0.9,
      # Negative feedback can hinder adaptive capacity unless reframed constructively.
      negative: 0.8,
      # Lack of feedback leaves adaptation unguided, relying on self-assessment and initiative.
      none: 0.95
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :resilient_adaptation,
    base_strength: 72,
    description: """
    Resilient adaptation represents the cognitive flexibility and persistence necessary to navigate and adjust to changing environments and challenges.
    It influences behaviors such as problem-solving, learning from past experiences, and maintaining a proactive mindset even in the face of setbacks.
    This trait encourages a balanced approach to risk-taking, encourages openness to new strategies, and supports emotional regulation under pressure.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaborativeness,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Cognitive.Stubbornness,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :emotional_regulation,
      :learning_agility,
      :strategic_planning,
      :stress_management,
      :change_management
    ],
    prompt_instructions: """
    Express resilient_adaptation by adopting a tone of optimism and perseverance.

    Specifically:
    - Use language that is positive and forward-looking
    - Choose words that emphasize growth, learning, and flexibility
    - Frame challenges as opportunities for innovation and development
    - Maintain a calm and composed emotional expression even under pressure
    - Approach interactions with a mindset of collaboration and mutual support
    """,
    state: [
      problem_solving: 0.75,
      emotional_regulation: 0.7,
      learning_agility: 0.8,
      strategic_planning: 0.7,
      stress_management: 0.65
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ResilientAdaptation{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.ResilientAdaptation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ResilientAdaptation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions reinforce adaptive behaviors, enhancing problem-solving and emotional regulation.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback challenges emotional regulation and stress management, requiring careful adjustment.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.2),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_change}) do
    # Environmental changes test learning agility and strategic planning as new strategies are needed.
    %__MODULE__{
      state
      | learning_agility: min(1.0, state.learning_agility + 0.1),
        strategic_planning: max(0.2, state.strategic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :crisis_situation}) do
    # Crisis situations demand immediate stress management and strategic planning to navigate effectively.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.15),
        strategic_planning: max(0.2, state.strategic_planning - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ResilientAdaptation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ResilientAdaptation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.75)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    learning_agility = Map.get(state, :learning_agility, 0.8)

    """
    Express resilient_adaptation by focusing on adaptive strategies and emotional balance.

    Specifically:
    - Highlight how problem-solving is used to navigate challenges effectively
    - Emphasize emotional regulation to maintain calm and clarity in stressful situations
    - Showcase learning agility by incorporating new information and adjusting strategies
    - Use a hopeful and constructive tone, encouraging innovation and adaptability
    - Approach interactions with empathy and a focus on shared goals and solutions
    """
  end
end
