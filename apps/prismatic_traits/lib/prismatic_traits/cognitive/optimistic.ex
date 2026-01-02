defmodule PrismaticTraits.Cognitive.Optimistic do
  @moduledoc """
  Optimistic trait implementation representing a hopeful and positive mindset.

  This trait reflects a tendency toward positive outlooks and influences how individuals approach challenges, setbacks, and opportunities with a belief in favorable outcomes.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `interpersonal_communication` - Interpersonal communication (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          stress_management: float(),
          goal_setting: float(),
          interpersonal_communication: float(),
          emotional_resilience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the optimistic outlook, boosting confidence and positivity.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly challenge optimism, but this trait tends to rebound quickly.
      negative: 0.7,
      # During conflict, optimism may be challenged, but can still provide resilience and hope.
      conflict: 0.6
    },
    task_nature: %{
      # Optimists tend to see challenges as opportunities for growth and learning.
      challenging: 1.1,
      # Routine tasks maintain a standard level of optimism.
      routine: 1.0,
      # Monotony may slightly dampen optimism, but not significantly.
      monotonous: 0.9,
      # High stakes situations invigorate an optimist's belief in positive outcomes.
      high_stakes: 1.2
    },
    social_environment: %{
      # Supportive environments significantly enhance an optimist's natural tendencies.
      supportive: 1.4,
      # Optimists can thrive in competitive settings with a balanced outlook.
      competitive: 1.0,
      # Hostile environments challenge optimism, but can foster resilience.
      hostile: 0.6,
      # Collaborative settings amplify optimism through shared goals and support.
      collaborative: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :optimistic,
    # Reflects a strong baseline intensity for optimistic tendencies
    base_strength: 70,
    description: """
    The optimistic trait embodies a hopeful and positive perspective on life's challenges and opportunities.
    Individuals with this trait tend to view setbacks as temporary and surmountable, often communicating in an encouraging and motivational style.
    This trait fosters a proactive approach to problem-solving, with an emphasis on potential positive outcomes and solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Cynicism,
      PrismaticTraits.Cognitive.Pessimism,
      PrismaticTraits.Cognitive.AnalyticalSkepticism,
      PrismaticTraits.Emotional.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :stress_management,
      :goal_setting,
      :interpersonal_communication,
      :emotional_resilience,
      :decision_making
    ],
    prompt_instructions: """
    Express optimism through a positive and forward-looking narrative.

    Specifically:
    - Use uplifting and encouraging language
    - Focus on possibilities and potential outcomes
    - Frame challenges as opportunities for growth
    - Express emotions with warmth and enthusiasm
    - Approach interactions with an open and supportive mindset
    """,
    state: [
      problem_solving: 0.8,
      stress_management: 0.75,
      goal_setting: 0.85,
      interpersonal_communication: 0.9,
      emotional_resilience: 0.8
    ]

  @impl true
@doc """
Handles the achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Optimistic{}
    iex> event = %{type: :achievement}
    iex> updated_state = PrismaticTraits.Cognitive.Optimistic.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Optimistic)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :achievement}) do

    # Achievements enhance optimistic traits, reinforcing belief in positive outcomes.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        goal_setting: min(1.0, state.goal_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks test optimism, but only slightly reduce positive outlook due to resilience.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.1),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    # Receiving support bolsters optimism, enhancing emotional resilience and communication.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.15),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism can challenge optimism, leading to a temporary dip in stress management.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.15),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Optimistic.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Optimistic.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.8)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.8)
    _goal_setting = Map.get(state, :goal_setting, 0.85)

    """
    Express optimism by highlighting positive outcomes and maintaining a hopeful tone.

    Specifically:
    - Use language that encourages and motivates
    - Frame challenges as opportunities with potential for growth
    - Highlight resilience and the ability to bounce back from setbacks
    - Maintain a warm and engaging emotional tone
    - Approach interactions with a focus on building and sustaining positive relationships
    """
  end
end
