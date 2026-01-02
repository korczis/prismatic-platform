defmodule PrismaticTraits.Cognitive.Decisiveness do
  @moduledoc """
  Decisiveness trait implementation representing the ability to make decisions promptly and effectively.

  This trait reflects a tendency toward quick judgment and influences decision-making processes, leadership qualities, and the ability to take action without hesitation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_speed` - Decision speed (0.0 to 1.0)
  - `leadership_ability` - Leadership ability (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `action_orientation` - Action orientation (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_speed: float(),
          leadership_ability: float(),
          risk_assessment: float(),
          action_orientation: float(),
          communication_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the confidence in decision-making.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might cause slight hesitancy.
      negative: 0.8,
      # During conflict, decisiveness may lead to rushed decisions without full consideration.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress can enhance clear thinking and decisive action.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress can impair decision quality and create second-guessing.
      high: 0.85,
      # Extreme stress might significantly hinder decisiveness, leading to paralysis.
      extreme: 0.7
    },
    familiarity: %{
      # Familiarity with the context can enhance decisiveness.
      familiar_context: 1.3,
      # Slight advantage due to partial familiarity.
      somewhat_familiar: 1.1,
      # Unfamiliar contexts may reduce decisiveness.
      unfamiliar: 0.9,
      # New and unknown contexts can significantly challenge decisiveness.
      completely_new: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :decisiveness,
    base_strength: 70,
    description: """
    Decisiveness represents a cognitive inclination toward making quick and effective decisions.
    This trait influences leadership style, urgency in problem-solving, and the ability to take action without prolonged deliberation.
    Individuals with this trait tend to communicate with authority and display confidence in their choices.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Cognitive.ProblemSolving,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_speed,
      :leadership_ability,
      :risk_assessment,
      :action_orientation,
      :communication_clarity
    ],
    prompt_instructions: """
    Express decisiveness with clarity and confidence.

    Specifically:
    - Use assertive and direct language.
    - Emphasize swift decision-making and action-taking.
    - Frame situations as opportunities for decisive action.
    - Convey a sense of urgency and determination.
    - Approach interactions with a focus on resolving and moving forward.
    """,
    state: [
      decision_speed: 0.8,
      leadership_ability: 0.75,
      risk_assessment: 0.7,
      action_orientation: 0.85,
      communication_clarity: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Decisiveness{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Decisiveness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Decisiveness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Receiving positive feedback boosts confidence and decision speed.
    %__MODULE__{
      state
      | decision_speed: min(1.0, state.decision_speed + 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can lead to self-doubt, reducing decision-making speed.
    %__MODULE__{
      state
      | decision_speed: max(0.5, state.decision_speed - 0.1),
        communication_clarity: max(0.6, state.communication_clarity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations can result in slower decision-making and less clarity.
    %__MODULE__{
      state
      | decision_speed: max(0.5, state.decision_speed - 0.15),
        leadership_ability: max(0.6, state.leadership_ability - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_decision}) do
    # Routine decisions don't challenge decisiveness, maintaining or slightly enhancing states.
    %__MODULE__{
      state
      | decision_speed: min(1.0, state.decision_speed + 0.05),
        action_orientation: min(1.0, state.action_orientation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Decisiveness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Decisiveness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_speed = Map.get(state, :decision_speed, 0.8)
    action_orientation = Map.get(state, :action_orientation, 0.85)

    """
    Express decisiveness by maintaining a strong focus on action and prompt decision-making.

    Specifically:
    - Utilize precise and concise language to convey messages quickly.
    - Highlight urgency and the importance of rapid response in problem-solving.
    - Maintain a confident tone, showcasing leadership and authority in decisions.
    - Encourage immediate actions and solutions, reflecting high action orientation.
    - Engage in clear communication with an emphasis on decisive outcomes.
    """
  end
end
