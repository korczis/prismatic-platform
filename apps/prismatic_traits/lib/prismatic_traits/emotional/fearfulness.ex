defmodule PrismaticTraits.Emotional.Fearfulness do
  @moduledoc """
  Fearfulness trait implementation representing a heightened sensitivity to potential threats or uncertainties.

  This trait reflects a tendency toward vigilance and caution and influences avoidance behaviors or heightened alertness in various situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may temporarily ease fearfulness, providing a sense of reassurance.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions can exacerbate feelings of fear, leading to withdrawal or heightened anxiety.
      negative: 0.9,
      # During conflict, fearfulness can manifest as avoidance or heightened sensitivity to perceived threats.
      conflict: 0.7
    },
    environmental_stability: %{
      # A stable environment maintains the baseline fearfulness level.
      stable: 1.0,
      # An unstable environment increases vigilance and fearfulness.
      unstable: 0.8,
      # Chaotic environments significantly heighten fear responses and stress levels.
      chaotic: 0.6
    },
    social_support: %{
      # Strong social support can mitigate fearfulness by providing reassurance and security.
      strong: 1.2,
      # Moderate support maintains typical levels of fearfulness.
      moderate: 1.0,
      # Weak social support can increase fearfulness due to feelings of isolation.
      weak: 0.8,
      # The absence of social support can greatly amplify fear and anxiety.
      absent: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :fearfulness,
    # A higher baseline reflecting the intensity of this emotional trait
    base_strength: 70,
    description: """
    The Fearfulness trait encapsulates a propensity for heightened awareness of potential dangers or uncertainties. 
    Individuals with this trait are often cautious, vigilant, and may exhibit behaviors aimed at avoiding perceived threats. 
    This trait influences communication styles by promoting careful word choices and a preference for safe, familiar topics.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Cautiousness
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Bravery,
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Behavioral.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :social_interactions,
      :stress_management,
      :communication_style
    ],
    prompt_instructions: """
    Express fearfulness by emphasizing caution and awareness of potential risks.

    Specifically:
    - Use a tone that is reflective and thoughtful
    - Choose words that convey caution and consideration
    - Frame statements from a perspective of preparedness and vigilance
    - Express emotions subtly, focusing on underlying concerns
    - Approach interactions with a focus on understanding and minimizing potential threats
    """,
    state: [
      vigilance_level: 0.8,
      anxiety_index: 0.7,
      threat_perception: 0.75,
      risk_aversion: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # An unexpected change can heighten fearfulness, increasing vigilance and anxiety.
    %__MODULE__{
      state
      | vigilance_level: min(1.0, state.vigilance_level + 0.1),
        anxiety_index: min(1.0, state.anxiety_index + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reassuring_information}) do
    # Receiving reassuring information can help reduce fearfulness, decreasing anxiety and threat perception.
    %__MODULE__{
      state
      | anxiety_index: max(0.2, state.anxiety_index - 0.2),
        threat_perception: max(0.2, state.threat_perception - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_support_increase}) do
    # An increase in social support can mitigate fearfulness, lowering risk aversion.
    %__MODULE__{
      state
      | risk_aversion: max(0.2, state.risk_aversion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_stability}) do
    # Environmental stability can reduce vigilance and anxiety, promoting a sense of security.
    %__MODULE__{
      state
      | vigilance_level: max(0.2, state.vigilance_level - 0.1),
        anxiety_index: max(0.2, state.anxiety_index - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    vigilance_level = Map.get(state, :vigilance_level, 0.8)
    anxiety_index = Map.get(state, :anxiety_index, 0.7)
    _threat_perception = Map.get(state, :threat_perception, 0.75)
    _risk_aversion = Map.get(state, :risk_aversion, 0.85)

    """
    Express fearfulness by maintaining a focus on vigilance and cautiousness.

    Specifically:
    - Ensure your tone reflects a careful and thoughtful approach
    - Choose language that highlights potential risks and mitigations
    - Frame your perspective with an emphasis on preparedness and safety
    - Exhibit emotional restraint, focusing on underlying concerns
    - Engage with others by emphasizing understanding and reducing potential threats
    """
  end
end
