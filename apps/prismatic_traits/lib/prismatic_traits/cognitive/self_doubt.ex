defmodule PrismaticTraits.Cognitive.SelfDoubt do
  @moduledoc """
  Self_doubt trait implementation representing a cognitive state characterized by uncertainty in one's abilities and decisions.

  This trait reflects a tendency toward introspection and hesitancy, and influences decision-making processes, communication styles, and the ability to take risks confidently.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `introspection_level` - Introspection level (0.0 to 1.0)
  - `decision_hesitancy` - Decision hesitancy (0.0 to 1.0)
  - `reassurance_seeking` - Reassurance seeking (0.0 to 1.0)
  - `self_critique` - Self critique (0.0 to 1.0)
  - `risk_aversion` - Risk aversion (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          introspection_level: float(),
          decision_hesitancy: float(),
          reassurance_seeking: float(),
          self_critique: float(),
          risk_aversion: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence, slightly diminishing self-doubt.
      positive: 1.2,
      # Baseline level, where self-doubt remains unaffected.
      neutral: 1.0,
      # Negative interactions reinforce self-doubt, leading to increased hesitation.
      negative: 0.8,
      # During conflict, self-doubt magnifies, causing retreat and introspection.
      conflict: 0.7
    },
    feedback_environment: %{
      # Supportive feedback can help mitigate self-doubt by reinforcing positive self-perceptions.
      supportive: 1.3,
      # Critical feedback exacerbates self-doubt, leading to a decrease in self-esteem.
      critical: 0.6,
      # Ambiguous feedback creates uncertainty, slightly increasing self-doubt.
      ambiguous: 0.9,
      # Lack of feedback fosters self-doubt due to the absence of external validation.
      absent: 0.85
    },
    decision_complexity: %{
      # Simple decisions reduce the impact of self-doubt, as they require less deliberation.
      simple: 1.1,
      # Baseline complexity, typical influence of self-doubt.
      moderate: 1.0,
      # Complex decisions increase self-doubt, as they demand more contemplation and risk assessment.
      complex: 0.75,
      # Extremely complex decisions heighten self-doubt, often leading to decision paralysis.
      extreme: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :self_doubt,
    base_strength: 70,
    description: """
    The Self_doubt trait embodies a cognitive style marked by introspective questioning and a lack of self-assurance. Individuals with this trait often engage in overthinking and are hesitant to assert their opinions or decisions.
    This trait influences behaviors such as second-guessing decisions, seeking excessive reassurance, and a tendency toward risk aversion.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SelfAssurance,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Optimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :communication_clarity,
      :self_perception,
      :emotional_resilience,
      :problem_solving
    ],
    prompt_instructions: """
    Express self-doubt through a cautious and reflective tone, using language that conveys uncertainty and careful consideration.

    Specifically:
    - Utilize tentative language and hedging words
    - Frame statements as questions to reflect internal deliberation
    - Express emotions subtly, focusing on introspection
    - Approach interactions with a focus on listening and understanding
    - Acknowledge limitations and seek collaborative input
    """,
    state: [
      introspection_level: 0.75,
      decision_hesitancy: 0.8,
      reassurance_seeking: 0.7,
      self_critique: 0.85,
      risk_aversion: 0.9
    ]

  @impl true
@doc """
Handles the receive_positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SelfDoubt{}
    iex> event = %{type: :receive_positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.SelfDoubt.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SelfDoubt)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :receive_positive_feedback}) do

    # Receiving positive feedback slightly reduces self-doubt, enhancing confidence and lowering introspection.
    %__MODULE__{
      state
      | introspection_level: max(0.5, state.introspection_level - 0.1),
        reassurance_seeking: max(0.5, state.reassurance_seeking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_criticism}) do
    # Encountering criticism increases self-doubt, elevating self-critique and risk aversion.
    %__MODULE__{
      state
      | self_critique: min(1.0, state.self_critique + 0.1),
        risk_aversion: min(1.0, state.risk_aversion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :make_complex_decision}) do
    # Facing a complex decision augments decision hesitancy and introspection, amplifying self-doubt.
    %__MODULE__{
      state
      | decision_hesitancy: min(1.0, state.decision_hesitancy + 0.2),
        introspection_level: min(1.0, state.introspection_level + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engage_in_supportive_discussion}) do
    # Engaging in supportive discussions lowers self-doubt, reducing risk aversion and boosting reassurance.
    %__MODULE__{
      state
      | risk_aversion: max(0.4, state.risk_aversion - 0.15),
        reassurance_seeking: max(0.4, state.reassurance_seeking - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SelfDoubt.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SelfDoubt.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    introspection_level = Map.get(state, :introspection_level, 0.75)
    decision_hesitancy = Map.get(state, :decision_hesitancy, 0.8)
    reassurance_seeking = Map.get(state, :reassurance_seeking, 0.7)
    _self_critique = Map.get(state, :self_critique, 0.85)
    _risk_aversion = Map.get(state, :risk_aversion, 0.9)

    """
    Express self_doubt by fostering a reflective and cautious communication style.

    Specifically:
    - Use introspective language that highlights internal debate (Introspection Level: #{introspection_level})
    - Frame decision-related discussions with hesitancy, showing careful contemplation (Decision Hesitancy: #{decision_hesitancy})
    - Seek affirmations subtly, indicating a need for external validation (Reassurance Seeking: #{reassurance_seeking})
    - Focus on understanding different viewpoints before forming conclusions
    - Recognize and articulate potential limitations and areas of uncertainty
    """
  end
end
