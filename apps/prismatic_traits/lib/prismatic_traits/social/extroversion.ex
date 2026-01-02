defmodule PrismaticTraits.Social.Extroversion do
  @moduledoc """
  Extroversion trait implementation representing a tendency towards sociability and outward expression.

  This trait reflects a tendency toward high energy in social interactions and influences behaviors such as engaging in group activities, expressing thoughts openly, and seeking social connections.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, extroversion is amplified, encouraging more engagement and energy.
      positive: 1.3,
      # Baseline where extroversion remains stable.
      neutral: 1.0,
      # In negative interactions, extroversion might be subdued, leading to withdrawal or reduced enthusiasm.
      negative: 0.7,
      # During conflict, extroversion may decrease as the focus shifts to resolution rather than social engagement.
      conflict: 0.6
    },
    social_setting: %{
      # In group settings, extroversion thrives, promoting active participation and leadership.
      group: 1.4,
      # Extroversion is balanced in one-on-one interactions, maintaining engagement without overwhelming presence.
      one_on_one: 1.0,
      # Solitude significantly reduces extroversion, as there is less opportunity for social interaction.
      solitude: 0.5,
      # In unfamiliar settings, extroversion may decrease slightly due to initial hesitance.
      unfamiliar: 0.8
    },
    activity_type: %{
      # Extroversion is enhanced in collaborative environments, encouraging teamwork and idea sharing.
      collaborative: 1.3,
      # Competition slightly boosts extroversion through the drive to outperform peers.
      competitive: 1.1,
      # Passive activities diminish extroversion, as there's little room for active participation.
      passive: 0.7,
      # Creative activities can fuel extroversion by allowing expression and innovation.
      creative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :extroversion,
    base_strength: 70,
    description: """
    Extroversion represents a vibrant and engaging approach to social interactions, characterized by a preference for being around others and a natural ease in expressing thoughts and emotions. Those with high extroversion are often seen as lively, talkative, and assertive, with a propensity to seek out and enjoy social gatherings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Social.Introversion,
      PrismaticTraits.Emotional.Reservedness,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_engagement,
      :emotional_expression,
      :energy_levels,
      :communication_style,
      :group_dynamics
    ],
    prompt_instructions: """
    Express extroversion by emphasizing enthusiasm and openness in interactions.

    Specifically:
    - Use a friendly and engaging tone
    - Choose inclusive and dynamic language
    - Focus on the collective experience from a group perspective
    - Express emotions vividly and openly
    - Approach interactions with a warm and inviting demeanor
    """,
    state: [
      social_engagement: 0.8,
      emotional_expression: 0.9,
      energy_levels: 0.85,
      communication_style: 0.75,
      group_dynamics: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do
    # In a social gathering, extroversion is naturally enhanced due to the abundance of social stimuli.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.15),
        energy_levels: min(1.0, state.energy_levels + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflict, extroversion may decrease as the focus shifts to managing the situation rather than socializing.
    %__MODULE__{
      state
      | social_engagement: max(0.3, state.social_engagement - 0.2),
        emotional_expression: max(0.4, state.emotional_expression - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_collaboration}) do
    # Creative collaboration boosts extroversion by merging social interaction with creative expression.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.15),
        group_dynamics: min(1.0, state.group_dynamics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_engagement = Map.get(state, :social_engagement, 0.8)
    emotional_expression = Map.get(state, :emotional_expression, 0.9)

    """
    Express extroversion by being vibrant and engaging in social contexts.

    Specifically:
    - Highlight social engagement with enthusiasm and positivity
    - Use emotionally expressive language to convey feelings vividly
    - Engage in conversations with an open and welcoming tone
    - Foster an inclusive atmosphere that encourages group participation
    - Maintain high energy levels to sustain lively interactions
    """
  end
end
