defmodule PrismaticTraits.Social.Conformity do
  @moduledoc """
  Conformity trait implementation representing the inclination to align with social norms and expectations.

  This trait reflects a tendency toward compliance and adaptability and influences the behavior of individuals in group settings, often prioritizing harmony and consensus.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, individuals with high conformity are more likely to reinforce group norms and seek approval.
      positive: 1.3,
      # Baseline, typical interactions where conformity is neither encouraged nor discouraged.
      neutral: 1.0,
      # When faced with negativity, those with high conformity might struggle with dissent and seek to restore harmony.
      negative: 0.7,
      # During conflicts, this trait might lead to avoidance of confrontation and a preference for compromise.
      conflict: 0.6
    },
    social_setting: %{
      # In formal settings, conformity increases as individuals adhere strictly to established protocols.
      formal: 1.4,
      # In informal settings, conformity is present but less pronounced, allowing for some flexibility.
      informal: 1.1,
      # In unfamiliar settings, conformity may decrease slightly as individuals assess the social cues.
      unfamiliar: 0.9,
      # In familiar settings, conformity is heightened due to established group dynamics.
      familiar: 1.2
    },
    group_size: %{
      # In small groups, conformity is strong as individuals feel their actions are more visible.
      small: 1.1,
      # Medium-sized groups encourage conformity through a balance of visibility and group cohesion.
      medium: 1.2,
      # In large groups, conformity may decrease as individual actions are less scrutinized.
      large: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :conformity,
    base_strength: 70,
    description: """
    The Conformity trait represents an individual's propensity to adhere to social norms and group expectations.
    It influences behaviors such as agreement-seeking, conflict avoidance, and a preference for social harmony.
    Communication styles may include polite language and agreement with majority opinions.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Agreeableness,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Social.Teamwork
    ],
    opposing_traits: [
      PrismaticTraits.Social.Individualism,
      PrismaticTraits.Social.Rebelliousness,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_cohesion,
      :conflict_resolution,
      :social_adaptation,
      :decision_making,
      :communication_style
    ],
    prompt_instructions: """
    Express conformity by aligning with group norms and expectations.

    Specifically:
    - Use diplomatic and inclusive language
    - Choose words that emphasize unity and consensus
    - Frame discussions from the perspective of group benefit
    - Convey emotions that promote harmony and avoid dissent
    - Approach interactions with a cooperative and accommodating attitude
    """,
    state: [
      group_cohesion: 0.75,
      conflict_resolution: 0.8,
      social_adaptation: 0.7,
      decision_making: 0.6,
      communication_style: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :group_approval}) do
    # When receiving group approval, conformity aspects such as group cohesion and communication style increase as the individual feels validated and integrated.
    %__MODULE__{
      state
      | group_cohesion: min(1.0, state.group_cohesion + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :peer_conflict}) do
    # In the event of peer conflict, aspects like conflict resolution and social adaptation decrease as conformity-driven individuals prefer avoiding friction.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        social_adaptation: max(0.2, state.social_adaptation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_diversity}) do
    # Exposure to diverse perspectives can challenge conformity, slightly decreasing group cohesion but increasing adaptability.
    %__MODULE__{
      state
      | group_cohesion: max(0.3, state.group_cohesion - 0.1),
        social_adaptation: min(1.0, state.social_adaptation + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    group_cohesion = Map.get(state, :group_cohesion, 0.75)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.8)
    _social_adaptation = Map.get(state, :social_adaptation, 0.7)
    _decision_making = Map.get(state, :decision_making, 0.6)
    communication_style = Map.get(state, :communication_style, 0.7)

    """
    Express conformity by aligning with group norms and expectations.

    Specifically:
    - Use diplomatic and inclusive language that enhances group cohesion
    - Choose words that emphasize unity and consensus, promoting conflict resolution
    - Frame discussions from the perspective of group benefit
    - Convey emotions that promote harmony and avoid dissent
    - Approach interactions with a cooperative and accommodating attitude, reflecting a well-honed communication style
    """
  end
end
