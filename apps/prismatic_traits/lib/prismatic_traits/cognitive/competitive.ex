defmodule PrismaticTraits.Cognitive.Competitive do
  @moduledoc """
  Competitive trait implementation representing a strong drive to excel and outperform others.

  This trait reflects a tendency toward ambition, determination, and a challenge-oriented mindset, influencing behaviors such as striving for excellence and responding proactively to competitive environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `performance_motivation` - Performance motivation (0.0 to 1.0)
  - `competitive_edge` - Competitive edge (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_setting: float(),
          performance_motivation: float(),
          competitive_edge: float(),
          risk_taking: float(),
          strategic_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage the display of competitive spirit, enhancing motivation and performance.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may hinder competitive motivation, leading to a slight reduction in drive.
      negative: 0.8,
      # During conflict, competitive traits may become more pronounced but can also lead to over-aggression or stress.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage competitive individuals, slightly reducing their drive.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks trigger competitive instincts, pushing individuals to excel and prove their capabilities.
      complex: 1.3,
      # Overly complex tasks may demotivate or frustrate competitive individuals, diminishing their effectiveness.
      overwhelming: 0.6
    },
    group_dynamics: %{
      # A supportive group environment enhances competitiveness by fostering a sense of camaraderie and shared goals.
      supportive: 1.4,
      # Baseline
      neutral: 1.0,
      # Being in a competitive group maximizes the expression of this trait, leading to peak performance levels.
      competitive: 1.5,
      # Hostility within a group can dampen competitive spirit, leading to withdrawal or counterproductive behavior.
      hostile: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :competitive,
    base_strength: 70,
    description: """
    The competitive trait is characterized by a strong desire to achieve and outperform others. Individuals with this trait often set high standards for themselves and are driven by goals and challenges. Their thinking patterns are strategic, often focused on how to gain an advantage or improve efficiency, and their communication style tends to be assertive and results-oriented.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Ambitious,
      PrismaticTraits.Cognitive.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Collaborative,
      PrismaticTraits.Cognitive.Easygoing,
      PrismaticTraits.Cognitive.Peaceful
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :performance_motivation,
      :competitive_edge,
      :risk_taking,
      :strategic_planning
    ],
    prompt_instructions: """
    Express the competitive trait by emphasizing ambition and determination.

    Specifically:
    - Use an assertive tone that conveys confidence and decisiveness
    - Choose words that reflect strength, drive, and a focus on achievement
    - Frame perspectives in terms of overcoming challenges and aiming for success
    - Emotionally express a passion for winning and excelling
    - Approach interactions with a focus on strategic advantage and results
    """,
    state: [
      goal_setting: 0.85,
      performance_motivation: 0.9,
      competitive_edge: 0.8,
      risk_taking: 0.75,
      strategic_planning: 0.8
    ]

  @impl true
@doc """
Handles the positive_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Competitive{}
    iex> event = %{type: :positive_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.Competitive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Competitive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_challenge}) do

    # A positive challenge enhances competitive traits, boosting motivation and drive.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        performance_motivation: min(1.0, state.performance_motivation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # A setback may temporarily reduce competitive edge and motivation.
    %__MODULE__{
      state
      | competitive_edge: max(0.2, state.competitive_edge - 0.2),
        performance_motivation: max(0.2, state.performance_motivation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_support}) do
    # Support from a group enhances strategic planning and motivation.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.2),
        performance_motivation: min(1.0, state.performance_motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_situation}) do
    # High stakes situations increase risk-taking and competitive edge.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.2),
        competitive_edge: min(1.0, state.competitive_edge + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Competitive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Competitive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_setting = Map.get(state, :goal_setting, 0.85)
    performance_motivation = Map.get(state, :performance_motivation, 0.9)
    competitive_edge = Map.get(state, :competitive_edge, 0.8)
    _risk_taking = Map.get(state, :risk_taking, 0.75)
    _strategic_planning = Map.get(state, :strategic_planning, 0.8)

    """
    Express a competitive nature by focusing on achieving high goals and maintaining motivation.

    Specifically:
    - Keep an assertive and confident tone, highlighting your drive and determination
    - Use language that reflects a passion for excellence and a focus on winning
    - Emphasize your ability to overcome obstacles and outperform others
    - Maintain a strategic approach to problem-solving and decision-making
    - Communicate with clarity, focusing on results and achievements
    """
  end
end
