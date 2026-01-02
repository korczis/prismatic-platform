defmodule PrismaticTraits.Cognitive.RiskTaking do
  @moduledoc """
  Risk_taking trait implementation representing an individual's propensity for engaging in behaviors that involve uncertainty and potential for loss or gain.

  This trait reflects a tendency toward adventurousness, bold decision-making, and influences behaviors such as entrepreneurial ventures and thrill-seeking activities.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_agility` - Decision making agility (0.0 to 1.0)
  - `thrill_seeking_intensity` - Thrill seeking intensity (0.0 to 1.0)
  - `strategic_risk_awareness` - Strategic risk awareness (0.0 to 1.0)
  - `boldness_in_action` - Boldness in action (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_agility: float(),
          thrill_seeking_intensity: float(),
          strategic_risk_awareness: float(),
          boldness_in_action: float()
        }


  @default_context_modifiers %{
    decision_scenario: %{
      # In high-stakes scenarios, this trait becomes more pronounced as individuals are more willing to take significant risks.
      high_stakes: 1.3,
      # Baseline scenario where the trait remains stable and unaffected.
      low_stakes: 1.0,
      # Time pressure increases risk-taking as quick decisions are needed.
      time_pressure: 1.4,
      # Higher uncertainty amplifies this trait as individuals are drawn to the potential rewards of risky situations.
      uncertainty: 1.5
    },
    social_influence: %{
      # Supportive social environments encourage risk-taking by providing a safety net.
      supportive: 1.2,
      # Baseline with neutral social influence.
      indifferent: 1.0,
      # Discouraging environments dampen risk-taking tendencies.
      discouraging: 0.8,
      # Competitive environments enhance risk-taking as individuals strive to outperform peers.
      competitive: 1.3
    },
    emotional_state: %{
      # Confidence boosts risk-taking behavior as individuals feel capable of handling outcomes.
      confident: 1.3,
      # Anxiety reduces risk-taking as individuals focus on potential negative outcomes.
      anxious: 0.7,
      # Excitement fuels risk-taking by heightening the allure of potential rewards.
      excited: 1.4,
      # A calm state maintains baseline risk-taking behavior.
      calm: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :risk_taking,
    # Reflects a strong baseline intensity for this trait
    base_strength: 70,
    description: """
    The risk-taking trait embodies a propensity for seeking out ventures and decisions that involve significant uncertainty and potential for both reward and loss.
    It influences behaviors such as bold entrepreneurship, thrill-seeking, and a willingness to challenge the status quo. Individuals with this trait often communicate in a direct and assertive style, showcasing a readiness to embrace challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Cognitive.ConservativeThinking,
      PrismaticTraits.Cognitive.Skepticism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :innovation_drive,
      :strategic_risk_management,
      :adventurous_spirit
    ],
    prompt_instructions: """
    Express risk-taking with an adventurous and bold demeanor.

    Specifically:
    - Use assertive and confident language
    - Emphasize potential rewards and opportunities
    - Frame situations in terms of growth and exploration
    - Convey enthusiasm and a readiness to embrace uncertainty
    - Approach interactions with a dynamic and proactive attitude
    """,
    state: [
      decision_making_agility: 0.7,
      thrill_seeking_intensity: 0.75,
      strategic_risk_awareness: 0.65,
      boldness_in_action: 0.8
    ]

  @impl true
@doc """
Handles the high_stakes_decision event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RiskTaking{}
    iex> event = %{type: :high_stakes_decision}
    iex> updated_state = PrismaticTraits.Cognitive.RiskTaking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RiskTaking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do

    # High-stakes decisions amplify risk-taking as the potential for significant gain or loss is evident.
    %__MODULE__{
      state
      | decision_making_agility: min(1.0, state.decision_making_agility + 0.2),
        strategic_risk_awareness: min(1.0, state.strategic_risk_awareness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reduces risk-taking as it highlights potential downsides and failures.
    %__MODULE__{
      state
      | thrill_seeking_intensity: max(0.2, state.thrill_seeking_intensity - 0.2),
        boldness_in_action: max(0.2, state.boldness_in_action - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment encourages risk-taking by providing reassurance and a perceived safety net.
    %__MODULE__{
      state
      | boldness_in_action: min(1.0, state.boldness_in_action + 0.15),
        decision_making_agility: min(1.0, state.decision_making_agility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure increases the urgency of decision-making, leading to heightened risk-taking.
    %__MODULE__{
      state
      | decision_making_agility: min(1.0, state.decision_making_agility + 0.1),
        strategic_risk_awareness: max(0.2, state.strategic_risk_awareness - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RiskTaking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RiskTaking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_agility = Map.get(state, :decision_making_agility, 0.7)
    thrill_seeking_intensity = Map.get(state, :thrill_seeking_intensity, 0.75)

    """
    Express risk-taking by focusing on decisive actions and adventurous pursuits.

    Specifically:
    - Highlight quick and effective decision-making approaches
    - Emphasize the excitement of venturing into unknown territories
    - Encourage innovative solutions and exploring uncharted paths
    - Communicate with enthusiasm and a sense of daring
    - Approach challenges with a fearless and strategic mindset
    """
  end
end
