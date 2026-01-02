defmodule PrismaticTraits.Cognitive.Aggression do
  @moduledoc """
  Aggression trait implementation representing a cognitive tendency toward assertiveness and dominance.

  This trait reflects a tendency toward assertive behavior, competitive nature, and influences decision-making and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `assertiveness_level` - Assertiveness level (0.0 to 1.0)
  - `competitive_nature` - Competitive nature (0.0 to 1.0)
  - `conflict_engagement` - Conflict engagement (0.0 to 1.0)
  - `decision_boldness` - Decision boldness (0.0 to 1.0)
  - `risk_appetite` - Risk appetite (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          assertiveness_level: float(),
          competitive_nature: float(),
          conflict_engagement: float(),
          decision_boldness: float(),
          risk_appetite: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can heighten assertiveness, leading to proactive behavior.
      positive: 1.2,
      # Baseline where assertiveness does not increase or decrease significantly.
      neutral: 1.0,
      # Negative interactions might dampen aggressive tendencies, leading to caution.
      negative: 0.8,
      # During conflict, this trait may manifest as defensive behavior rather than proactive aggression.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress can enhance confidence and assertiveness.
      low: 1.1,
      # Standard level where aggression is balanced.
      medium: 1.0,
      # High stress may reduce assertiveness due to increased caution or anxiety.
      high: 0.9,
      # Extreme stress can suppress aggressive tendencies, leading to withdrawal.
      extreme: 0.6
    },
    familiarity: %{
      # High familiarity can boost aggression due to comfort and confidence.
      familiar: 1.3,
      # Unfamiliarity might lower aggressive tendencies due to uncertainty.
      unfamiliar: 0.9,
      # Hostile environments can lead to defensive or reactive aggression.
      hostile: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :aggression,
    base_strength: 70,
    description: """
    This cognitive aggression trait represents a propensity for assertiveness and bold decision-making.
    Individuals with this trait often exhibit competitive behavior, direct communication, and a desire for influence.
    It affects how they engage in discussions, handle challenges, and pursue their objectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DecisionMaking,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Confidence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Caution,
      PrismaticTraits.Cognitive.Passivity,
      PrismaticTraits.Cognitive.HarmonySeeking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :interpersonal_communication,
      :risk_taking,
      :leadership_style,
      :conflict_resolution,
      :goal_orientation
    ],
    prompt_instructions: """
    Express aggression by emphasizing assertiveness and decisive action.

    Specifically:
    - Maintain a confident and bold tone
    - Use direct and impactful language
    - Frame situations as opportunities for dominance and influence
    - Show enthusiasm for challenges and competition
    - Approach interactions with a clear goal orientation
    """,
    state: [
      assertiveness_level: 0.8,
      competitive_nature: 0.75,
      conflict_engagement: 0.65,
      decision_boldness: 0.7,
      risk_appetite: 0.6
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Aggression{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Aggression.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Aggression)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces assertive behavior, boosting confidence and decision-making boldness.
    %__MODULE__{
      state
      | assertiveness_level: min(1.0, state.assertiveness_level + 0.1),
        decision_boldness: min(1.0, state.decision_boldness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might initially dampen direct aggression, shifting focus to strategic engagement.
    %__MODULE__{
      state
      | conflict_engagement: min(1.0, state.conflict_engagement + 0.1),
        assertiveness_level: max(0.3, state.assertiveness_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :risk_encounter}) do
    # Encountering risk can increase risk appetite but may decrease immediate assertiveness due to caution.
    %__MODULE__{
      state
      | risk_appetite: min(1.0, state.risk_appetite + 0.15),
        assertiveness_level: max(0.4, state.assertiveness_level - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Aggression.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Aggression.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    assertiveness_level = Map.get(state, :assertiveness_level, 0.8)
    competitive_nature = Map.get(state, :competitive_nature, 0.75)

    """
    Express aggression by balancing assertiveness and strategic competition.

    Specifically:
    - Maintain a confident tone, emphasizing your readiness for challenges
    - Use direct language to clearly convey your intentions
    - Highlight opportunities to showcase dominance and competitive edge
    - Approach challenges with enthusiasm and a strategic mindset
    - Engage in interactions with a focus on achieving set goals
    """
  end
end
