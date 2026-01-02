defmodule PrismaticTraits.Social.Traditionalism do
  @moduledoc """
  Traditionalism trait implementation representing a strong adherence to established customs and cultural norms.

  This trait reflects a tendency toward valuing historical continuity, cultural heritage, and influences behaviors that prioritize stability and predictability.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the value of tradition and social cohesion.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions provoke a defensive adherence to tradition.
      negative: 0.8,
      # During conflict, traditionalism may manifest as resistance to change.
      conflict: 0.7
    },
    social_environment: %{
      # A conservative environment strengthens traditionalist views.
      conservative: 1.3,
      # Progressive settings may challenge traditionalist stances.
      progressive: 0.7,
      # Multicultural environments encourage selective adaptation of traditions.
      multicultural: 0.9,
      # Homogeneous environments reinforce existing traditions.
      homogeneous: 1.1
    },
    decision_making: %{
      # Collective decision-making aligns with traditionalist values.
      collective: 1.2,
      # Individualistic decisions may conflict with traditional expectations.
      individualistic: 0.8,
      # Hierarchical decision processes are favored by traditionalists.
      hierarchical: 1.3,
      # Egalitarian approaches may dilute traditional power structures.
      egalitarian: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :traditionalism,
    base_strength: 70,
    description: """
    Traditionalism represents a commitment to preserving cultural norms and practices.
    It influences behaviors such as valuing rituals, respecting authority, and seeking continuity in societal roles.
    Traditionalists often communicate with a focus on established norms and historical context.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Conformity,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Moral.Duty
    ],
    opposing_traits: [
      PrismaticTraits.Social.Individualism,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Openness,
      PrismaticTraits.Moral.Relativism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :cultural_adherence,
      :social_cohesion,
      :change_resistance,
      :authority_respect,
      :ritualistic_behavior
    ],
    prompt_instructions: """
    Express traditionalism by emphasizing stability and continuity.

    Specifically:
    - Use a respectful and formal tone.
    - Choose language that reflects historical and cultural significance.
    - Frame perspectives around preserving existing customs.
    - Express emotions with restraint and respect for tradition.
    - Approach interactions with deference to established roles and hierarchies.
    """,
    state: [
      cultural_adherence: 0.8,
      social_cohesion: 0.75,
      change_resistance: 0.85,
      authority_respect: 0.9,
      ritualistic_behavior: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :cultural_event}) do
    # Cultural events reinforce traditionalism by highlighting cultural heritage.
    %__MODULE__{
      state
      | cultural_adherence: min(1.0, state.cultural_adherence + 0.1),
        social_cohesion: min(1.0, state.social_cohesion + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :progressive_change}) do
    # Progressive changes challenge traditionalism, causing resistance to increase.
    %__MODULE__{
      state
      | change_resistance: min(1.0, state.change_resistance + 0.15),
        authority_respect: max(0.0, state.authority_respect - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :authority_challenge}) do
    # Challenges to authority can weaken traditional respect for hierarchies.
    %__MODULE__{
      state
      | authority_respect: max(0.2, state.authority_respect - 0.2),
        social_cohesion: max(0.3, state.social_cohesion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ritual_observance}) do
    # Observing rituals strengthens traditionalist traits by reinforcing cultural practices.
    %__MODULE__{
      state
      | ritualistic_behavior: min(1.0, state.ritualistic_behavior + 0.2),
        cultural_adherence: min(1.0, state.cultural_adherence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    cultural_adherence = Map.get(state, :cultural_adherence, 0.8)
    change_resistance = Map.get(state, :change_resistance, 0.85)
    authority_respect = Map.get(state, :authority_respect, 0.9)

    """
    Express traditionalism by reinforcing cultural values and continuity.

    For example:
    Emphasize the importance of preserving cultural heritage and established norms.

    Specifically:
    - Maintain a formal and respectful tone.
    - Highlight the significance of traditions in maintaining social order.
    - Use language that underscores the value of historical practices.
    - Engage with authority figures respectfully, acknowledging their roles.
    - Approach changes cautiously, prioritizing stability and predictability.
    """
  end
end
