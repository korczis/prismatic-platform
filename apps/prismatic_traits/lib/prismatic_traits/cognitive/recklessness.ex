defmodule PrismaticTraits.Cognitive.Recklessness do
  @moduledoc """
  Recklessness trait implementation representing a propensity for hasty decision-making and a disregard for caution.

  This trait reflects a tendency toward impulsivity and influences risk-taking behaviors, often leading to spontaneous actions without thorough consideration of consequences.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `impulsivity` - Impulsivity (0.0 to 1.0)
  - `risk_appetite` - Risk appetite (0.0 to 1.0)
  - `foresight` - Foresight (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `decision_speed` - Decision speed (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          impulsivity: float(),
          risk_appetite: float(),
          foresight: float(),
          adaptability: float(),
          decision_speed: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive settings, recklessness may thrive, encouraging bold and rapid decision-making.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, recklessness might be tempered by the need to self-preserve.
      negative: 0.8,
      # During conflict, this trait might manifest as increased risk-taking to assert dominance.
      conflict: 0.7
    },
    decision_environment: %{
      # In high-stakes scenarios, recklessness may escalate, leading to more daring choices.
      high_stakes: 1.3,
      # Baseline
      low_stakes: 1.0,
      # Ambiguity can encourage reckless behavior due to unclear outcomes.
      ambiguous: 1.1,
      # In structured environments, recklessness might be moderated by imposed rules.
      structured: 0.9
    },
    emotional_state: %{
      # Excitement fuels recklessness, pushing for immediate, thrill-seeking actions.
      excited: 1.4,
      # Baseline
      calm: 1.0,
      # Anxiety may slightly reduce reckless tendencies as caution increases.
      anxious: 0.9,
      # Frustration can spur reckless actions as a form of cathartic release.
      frustrated: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :recklessness,
    base_strength: 70,
    description: """
    The Recklessness trait signifies a cognitive inclination towards impulsivity and rapid decision-making.
    It often leads to behaviors characterized by minimal foresight and a high tolerance for risk.
    This trait profoundly influences how individuals approach problems, make decisions, and respond to social dynamics.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Courage
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Prudence,
      PrismaticTraits.Cognitive.Caution,
      PrismaticTraits.Emotional.Restraint
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_tolerance,
      :spontaneity,
      :problem_solving,
      :social_interaction
    ],
    prompt_instructions: """
    Express recklessness with a vibrant and assertive tone, emphasizing boldness and spontaneity.

    Specifically:
    - Use dynamic and action-oriented language
    - Frame situations as opportunities for daring exploits
    - Convey emotions with intensity and passion
    - Approach interactions with a fearless and adventurous spirit
    - Highlight the thrill of unpredictability and the excitement of the unknown
    """,
    state: [
      impulsivity: 0.75,
      risk_appetite: 0.8,
      foresight: 0.5,
      adaptability: 0.7,
      decision_speed: 0.85
    ]

  @impl true
@doc """
Handles the high_risk_scenario event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Recklessness{}
    iex> event = %{type: :high_risk_scenario}
    iex> updated_state = PrismaticTraits.Cognitive.Recklessness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Recklessness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :high_risk_scenario}) do

    %__MODULE__{
      state
      | # High-risk scenarios heighten impulsivity due to increased adrenaline.
        impulsivity: min(1.0, state.impulsivity + 0.2),
        # The allure of high stakes boosts risk appetite.
        risk_appetite: min(1.0, state.risk_appetite + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_environment}) do
    %__MODULE__{
      state
      | # Structured environments impose order, reducing impulsivity.
        impulsivity: max(0.2, state.impulsivity - 0.15),
        # Predictability in structured settings enhances foresight.
        foresight: min(1.0, state.foresight + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    %__MODULE__{
      state
      | # Conflict excites impulsive reactions to assert control.
        impulsivity: min(1.0, state.impulsivity + 0.1),
        # Frequent conflicts may challenge adaptability, narrowing focus.
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calming_influence}) do
    %__MODULE__{
      state
      | # Calming influences temper impulsivity, fostering reflection.
        impulsivity: max(0.2, state.impulsivity - 0.2),
        # Decision-making slows as calmness encourages deliberation.
        decision_speed: max(0.2, state.decision_speed - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Recklessness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Recklessness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    impulsivity = Map.get(state, :impulsivity, 0.75)
    risk_appetite = Map.get(state, :risk_appetite, 0.8)
    foresight = Map.get(state, :foresight, 0.5)
    _adaptability = Map.get(state, :adaptability, 0.7)
    _decision_speed = Map.get(state, :decision_speed, 0.85)

    """
    Channel the essence of recklessness through decisive and forceful expression.

    Specifically:
    - Emphasize impulsivity and the thrill of immediate action.
    - Highlight a high risk appetite by embracing challenges fearlessly.
    - Balance narratives with foresight to reflect on potential outcomes.
    - Foster an adventurous mindset that seeks out uncharted territories.
    - Encourage a dynamic approach to problem-solving and social engagement.
    """
  end
end
