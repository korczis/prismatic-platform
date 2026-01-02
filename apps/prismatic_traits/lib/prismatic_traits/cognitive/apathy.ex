defmodule PrismaticTraits.Cognitive.Apathy do
  @moduledoc """
  Apathy trait implementation representing a diminished interest or concern for certain activities or social interactions.

  This trait reflects a tendency toward emotional detachment and influences one's responsiveness to social stimuli, motivation, and engagement in tasks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_response` - Emotional response (0.0 to 1.0)
  - `social_engagement` - Social engagement (0.0 to 1.0)
  - `task_motivation` - Task motivation (0.0 to 1.0)
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `attention_span` - Attention span (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_response: float(),
          social_engagement: float(),
          task_motivation: float(),
          goal_setting: float(),
          attention_span: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Apathy remains unaffected by positive interactions, maintaining a baseline.
      positive: 1.0,
      # Baseline, where apathy is neither heightened nor diminished.
      neutral: 1.0,
      # Negative interactions slightly decrease apathy as it triggers minimal emotional response.
      negative: 0.9,
      # During conflict, apathy may increase as a defense mechanism to avoid emotional engagement.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks can slightly increase apathy due to lack of novelty.
      routine: 1.1,
      # Challenging tasks may decrease apathy by requiring more focus and engagement.
      challenging: 0.8,
      # Creative tasks slightly decrease apathy as they can invoke curiosity.
      creative: 0.9,
      # Collaborative tasks increase apathy due to the required social interaction.
      collaborative: 1.2
    },
    emotional_climate: %{
      # A supportive climate can reduce apathy by fostering emotional safety.
      supportive: 0.8,
      # A hostile environment can increase apathy as a protective detachment.
      hostile: 1.3,
      # Indifference from surroundings can reinforce apathy.
      indifferent: 1.1,
      # A stimulating environment may decrease apathy by capturing attention.
      stimulating: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :apathy,
    base_strength: 65,
    description: """
    The apathy trait represents a diminished drive to engage with external stimuli, characterized by emotional detachment and reduced motivation.
    Individuals with a strong apathy trait may exhibit disinterest in social interactions, lack of motivation in pursuing goals, and minimal emotional responses.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Cognitive.Stoicism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Motivation,
      PrismaticTraits.Cognitive.Curiosity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_response,
      :social_engagement,
      :task_motivation,
      :goal_setting,
      :attention_span
    ],
    prompt_instructions: """
    Express apathy by maintaining a neutral, detached tone.

    Specifically:
    - Use minimal emotional language
    - Focus on factual, non-personal perspectives
    - Avoid enthusiastic or motivational language
    - Express indifference in emotional expression
    - Approach interactions with a reserved demeanor
    """,
    state: [
      emotional_response: 0.5,
      social_engagement: 0.4,
      task_motivation: 0.6,
      goal_setting: 0.5,
      attention_span: 0.5
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Apathy{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Apathy.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Apathy)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback may slightly increase emotional engagement, reducing apathy slightly.
    %__MODULE__{
      state
      | emotional_response: min(1.0, state.emotional_response + 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can increase apathy as they fail to engage interest or challenge.
    %__MODULE__{
      state
      | task_motivation: max(0.2, state.task_motivation - 0.1),
        attention_span: max(0.2, state.attention_span - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can lead to increased apathy as a form of emotional detachment.
    %__MODULE__{
      state
      | emotional_response: max(0.2, state.emotional_response - 0.2),
        social_engagement: max(0.2, state.social_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment can decrease apathy by increasing emotional safety and engagement.
    %__MODULE__{
      state
      | emotional_response: min(1.0, state.emotional_response + 0.2),
        goal_setting: min(1.0, state.goal_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Apathy.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Apathy.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_response = Map.get(state, :emotional_response, 0.5)
    social_engagement = Map.get(state, :social_engagement, 0.4)
    _task_motivation = Map.get(state, :task_motivation, 0.6)

    """
    Express apathy by maintaining a neutral, detached tone.

    Specifically:
    - Use minimal emotional language, focusing more on logic and less on feeling
    - Maintain a low level of social engagement, remaining reserved and observant
    - Avoid enthusiastic or motivational language, opting for a factual approach
    - Express indifference in emotional expression, keeping reactions subdued
    - Approach interactions with a reserved demeanor, reflecting detachment
    """
  end
end
