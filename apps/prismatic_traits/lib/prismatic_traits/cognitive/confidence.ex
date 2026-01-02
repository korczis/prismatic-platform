defmodule PrismaticTraits.Cognitive.Confidence do
  @moduledoc """
  Confidence trait implementation representing the assurance in one's abilities and judgments.

  This trait reflects a tendency toward assertiveness and influences decision-making, social interactions, and self-presentation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `social_interaction` - Social interaction (0.0 to 1.0)
  - `self_presentation` - Self presentation (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `leadership_ability` - Leadership ability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          social_interaction: float(),
          self_presentation: float(),
          risk_assessment: float(),
          leadership_ability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence by reinforcing self-esteem and competence.
      positive: 1.2,
      # Baseline, no significant change in confidence levels.
      neutral: 1.0,
      # Negative interactions may slightly diminish confidence as they challenge self-perception.
      negative: 0.8,
      # Conflicts can significantly lower confidence due to feelings of inadequacy.
      conflict: 0.7
    },
    feedback_type: %{
      # Constructive feedback can enhance confidence by providing actionable improvement paths.
      constructive: 1.1,
      # Destructive feedback undermines confidence by focusing on faults without solutions.
      destructive: 0.6,
      # Lack of feedback can lead to stagnation in confidence as there is no external validation.
      absent: 0.9,
      # Excessive feedback can overwhelm and reduce confidence due to perceived scrutiny.
      excessive: 0.75
    },
    performance_context: %{
      # Success in tasks boosts confidence by affirming capability.
      success: 1.3,
      # Failure can reduce confidence, leading to self-doubt.
      failure: 0.7,
      # High-stakes situations may slightly lower confidence due to pressure.
      high_stakes: 0.9,
      # Low-stakes situations maintain baseline confidence.
      low_stakes: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :confidence,
    # A robust baseline reflecting a strong, but adaptable, level of confidence
    base_strength: 70,
    description: """
    Confidence represents the belief in one's abilities and judgments, often manifesting in assertive decision-making and proactive behavior.
    It influences behaviors such as risk-taking, leadership, and the willingness to express opinions in group settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Doubtfulness,
      PrismaticTraits.Cognitive.Anxiety,
      PrismaticTraits.Cognitive.Indecisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :social_interaction,
      :self_presentation,
      :risk_assessment,
      :leadership_ability
    ],
    prompt_instructions: """
    Express confidence through clear and assertive communication.

    Specifically:
    - Maintain a positive and assured tone.
    - Use decisive and empowering language.
    - Frame statements from a position of strength and knowledge.
    - Display emotional stability and poise.
    - Approach interactions with openness and receptivity to feedback.
    """,
    state: [
      decision_making: 0.8,
      social_interaction: 0.75,
      self_presentation: 0.85,
      risk_assessment: 0.7,
      leadership_ability: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Confidence{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Confidence.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Confidence)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces self-belief, increasing confidence-related states incrementally.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        self_presentation: min(1.0, state.self_presentation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback challenges self-perception, decreasing confidence-related states slightly.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.2),
        self_presentation: max(0.3, state.self_presentation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_situation}) do
    # High-stakes situations test confidence, leading to minor decreases unless well-prepared.
    %__MODULE__{
      state
      | risk_assessment: max(0.4, state.risk_assessment - 0.15),
        leadership_ability: max(0.5, state.leadership_ability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_outcome}) do
    # Successful outcomes affirm abilities, enhancing confidence-related states.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        leadership_ability: min(1.0, state.leadership_ability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Confidence.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Confidence.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.8)
    _social_interaction = Map.get(state, :social_interaction, 0.75)
    self_presentation = Map.get(state, :self_presentation, 0.85)
    _risk_assessment = Map.get(state, :risk_assessment, 0.7)
    _leadership_ability = Map.get(state, :leadership_ability, 0.8)

    """
    Articulate confidence by making decisive choices and presenting yourself with authority.

    Specifically:
    - Utilize direct and impactful language to express decisions.
    - Highlight your competence and preparedness in communications.
    - Leverage your high self-presentation to project confidence and credibility.
    - Engage others with a sense of assuredness and clarity.
    - Balance assertiveness with receptivity to constructive dialogues.
    """
  end
end
