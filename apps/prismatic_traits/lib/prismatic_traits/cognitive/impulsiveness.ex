defmodule PrismaticTraits.Cognitive.Impulsiveness do
  @moduledoc """
  Impulsiveness trait implementation representing a tendency towards spontaneous decision-making and immediate reactions.

  This trait reflects a tendency toward quick, unreflected actions and influences behaviors like risk-taking and prioritization of short-term rewards over long-term benefits.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `emotional_reactivity` - Emotional reactivity (0.0 to 1.0)
  - `spontaneous_speech` - Spontaneous speech (0.0 to 1.0)
  - `attention_span` - Attention span (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          risk_assessment: float(),
          emotional_reactivity: float(),
          spontaneous_speech: float(),
          attention_span: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions might encourage impulsive actions due to heightened emotions and excitement.
      positive: 1.2,
      # Baseline, where impulsiveness is at its standard operational level.
      neutral: 1.0,
      # Negative interactions may dampen impulsiveness as the individual may become more cautious.
      negative: 0.8,
      # Conflict situations can lead to decreased impulsiveness due to increased anxiety and risk of repercussions.
      conflict: 0.7
    },
    decision_environment: %{
      # Under high pressure, impulsiveness may increase due to the urgency.
      high_pressure: 1.3,
      # In low-stakes situations, impulsiveness slightly increases as the perceived risk is lower.
      low_stakes: 1.1,
      # High-stakes can lead to reduced impulsiveness as the consequences are more significant.
      high_stakes: 0.9,
      # Familiar environments may lead to more impulsive actions due to a sense of comfort and predictability.
      familiar: 1.1
    },
    emotional_state: %{
      # Excitement can significantly boost impulsive actions due to heightened emotional arousal.
      excited: 1.4,
      # Baseline where impulsiveness is balanced.
      calm: 1.0,
      # Anxiety can decrease impulsiveness as fear of outcomes becomes more pronounced.
      anxious: 0.8,
      # Boredom might lead to increased impulsiveness as a way to seek stimulation.
      bored: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :impulsiveness,
    base_strength: 70,
    description: """
    Impulsiveness represents a cognitive tendency to act spontaneously, often without thorough deliberation. 
    It influences behaviors such as risk-taking, prioritization of short-term rewards, and spontaneous communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Expressiveness,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.SelfDiscipline
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :emotional_reactivity,
      :spontaneous_speech,
      :attention_span
    ],
    prompt_instructions: """
    Express impulsiveness through energetic and spontaneous language.

    Specifically:
    - Use vivid and dynamic word choice to convey excitement
    - Frame situations as opportunities for immediate action
    - Express a high degree of emotional engagement
    - Approach interactions with enthusiasm and openness to new experiences
    """,
    state: [
      decision_making: 0.7,
      risk_assessment: 0.6,
      emotional_reactivity: 0.8,
      spontaneous_speech: 0.75,
      attention_span: 0.65
    ]

  @impl true
@doc """
Handles the opportunity_presented event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Impulsiveness{}
    iex> event = %{type: :opportunity_presented}
    iex> updated_state = PrismaticTraits.Cognitive.Impulsiveness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Impulsiveness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :opportunity_presented}) do

    # An opportunity presented can increase impulsiveness as the individual may feel compelled to act quickly to seize the chance.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High-stress situations might reduce impulsiveness due to the need for cautious decision-making.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.2),
        emotional_reactivity: max(0.3, state.emotional_reactivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can slightly lower impulsiveness as they require regular, predictable actions.
    %__MODULE__{
      state
      | attention_span: min(1.0, state.attention_span + 0.05),
        spontaneous_speech: max(0.5, state.spontaneous_speech - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exciting_news}) do
    # Exciting news can increase impulsiveness due to heightened emotional reactivity.
    %__MODULE__{
      state
      | emotional_reactivity: min(1.0, state.emotional_reactivity + 0.2),
        spontaneous_speech: min(1.0, state.spontaneous_speech + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Impulsiveness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Impulsiveness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    emotional_reactivity = Map.get(state, :emotional_reactivity, 0.8)
    _risk_assessment = Map.get(state, :risk_assessment, 0.6)

    """
    Express impulsiveness with dynamic and spontaneous energy.

    Specifically:
    - Emphasize quick decision-making and action when decision_making is high
    - Highlight emotional engagement and enthusiasm when emotional_reactivity is high
    - Use lively and vivid language to convey excitement and immediacy
    - Encourage a focus on present opportunities and immediate experiences
    """
  end
end
