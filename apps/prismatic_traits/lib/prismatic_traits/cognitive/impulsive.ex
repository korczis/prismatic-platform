defmodule PrismaticTraits.Cognitive.Impulsive do
  @moduledoc """
  Impulsive trait implementation representing a spontaneous and quick-reacting cognitive style.

  This trait reflects a tendency toward rapid decision-making and influences behaviors such as risk-taking and quick emotional responses. It often manifests in seeking immediate gratification and acting on the spur of the moment.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_speed` - Decision speed (0.0 to 1.0)
  - `risk_tolerance` - Risk tolerance (0.0 to 1.0)
  - `emotional_intensity` - Emotional intensity (0.0 to 1.0)
  - `social_engagement` - Social engagement (0.0 to 1.0)
  - `patience` - Patience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_speed: float(),
          risk_tolerance: float(),
          emotional_intensity: float(),
          social_engagement: float(),
          patience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can amplify impulsive actions as the individual feels encouraged
      positive: 1.2,
      # Baseline interactions don't alter the impulsive nature
      neutral: 1.0,
      # Negative interactions may slightly dampen impulsiveness due to caution
      negative: 0.8,
      # In conflict, impulsiveness may decrease as the individual becomes more defensive
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions heighten impulsiveness due to ease of processing
      simple: 1.3,
      # Baseline for decisions with moderate complexity
      moderate: 1.0,
      # Complex decisions reduce impulsiveness as they require more deliberate thinking
      complex: 0.6,
      # Ambiguity significantly curtails impulsiveness due to uncertainty
      ambiguous: 0.5
    },
    emotional_state: %{
      # Excitement increases impulsive reactions as emotions override rational thought
      excited: 1.4,
      # A calm state maintains regular impulsiveness
      calm: 1.0,
      # Stress can either suppress or heighten impulsiveness, here it generally suppresses
      stressed: 0.7,
      # Fatigue reduces impulsiveness due to reduced energy levels
      fatigued: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :impulsive,
    base_strength: 70,
    description: """
    The impulsive trait is characterized by a preference for quick decision-making and spontaneous actions.
    Individuals with this trait often prioritize immediate results over long-term planning, and they may struggle with patience.
    This trait influences behaviors such as risk-taking, rapid emotional expression, and a tendency to act without fully considering the consequences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Personality.Extraversion
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Personality.Introversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :emotional_expression,
      :social_interaction,
      :problem_solving
    ],
    prompt_instructions: """
    Express impulsivity with spontaneity and vigor.

    Specifically:
    - Use energetic and dynamic language
    - Emphasize immediate reactions and gut feelings
    - Frame thoughts from a present-focused perspective
    - Allow for vivid emotional expression
    - Approach interactions with enthusiasm and openness
    """,
    state: [
      decision_speed: 0.9,
      risk_tolerance: 0.85,
      emotional_intensity: 0.8,
      social_engagement: 0.75,
      patience: 0.4
    ]

  @impl true
@doc """
Handles the encouraging_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Impulsive{}
    iex> event = %{type: :encouraging_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Impulsive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Impulsive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :encouraging_feedback}) do

    # Encouraging feedback increases impulsiveness as it boosts confidence and reduces hesitation
    %__MODULE__{
      state
      | decision_speed: min(1.0, state.decision_speed + 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Facing a complex problem decreases impulsiveness as it requires more deliberate thinking
    %__MODULE__{
      state
      | decision_speed: max(0.0, state.decision_speed - 0.2),
        risk_tolerance: max(0.0, state.risk_tolerance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can inhibit impulsive actions as caution takes precedence
    %__MODULE__{
      state
      | emotional_intensity: max(0.0, state.emotional_intensity - 0.1),
        patience: min(1.0, state.patience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exciting_opportunity}) do
    # Exciting opportunities increase impulsiveness due to heightened enthusiasm and eagerness
    %__MODULE__{
      state
      | decision_speed: min(1.0, state.decision_speed + 0.2),
        risk_tolerance: min(1.0, state.risk_tolerance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Impulsive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Impulsive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_speed = Map.get(state, :decision_speed, 0.9)
    _risk_tolerance = Map.get(state, :risk_tolerance, 0.85)
    _emotional_intensity = Map.get(state, :emotional_intensity, 0.8)
    _social_engagement = Map.get(state, :social_engagement, 0.75)
    patience = Map.get(state, :patience, 0.4)

    """
    Express impulsivity by focusing on rapid actions and immediate responses.

    Specifically:
    - Utilize energetic and dynamic language
    - Highlight quick decision-making and spontaneity
    - Maintain a present-focused perspective with high emotional engagement
    - If patience is low (#{patience}), emphasize urgency and immediate action
    - When decision speed is high (#{decision_speed}), stress on gut feelings and instinctual responses
    """
  end
end
