defmodule PrismaticTraits.Social.Disengagement do
  @moduledoc """
  Disengagement trait implementation representing a withdrawal from social interaction and emotional involvement.

  This trait reflects a tendency toward aloofness and emotional detachment and influences behaviors and responses such as reduced empathy and limited social engagement.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction may slightly motivate engagement but generally remains unaffected.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions reinforce withdrawal and emotional distance.
      negative: 0.7,
      # Conflict situations significantly increase the likelihood of retreat and disengagement.
      conflict: 0.6
    },
    social_setting: %{
      # Crowded environments can trigger feelings of being overwhelmed, leading to withdrawal.
      crowded: 0.8,
      # Smaller, intimate settings may slightly encourage engagement due to comfort levels.
      intimate: 1.2,
      # Unfamiliar settings promote caution and can lead to disengagement.
      unfamiliar: 0.9,
      # Routine settings provide a neutral influence with no major effect on disengagement.
      routine: 1.0
    },
    emotional_state: %{
      # High stress levels exacerbate the tendency to disengage from social interactions.
      stressed: 0.7,
      # A calm state can slightly mitigate disengagement, promoting a balanced interaction.
      calm: 1.1,
      # Anxiety can increase emotional distance and reduce social interaction.
      anxious: 0.8,
      # Contentment presents a neutral baseline, with no significant impact on disengagement.
      content: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :disengagement,
    # Reflects a strong baseline intensity for social disengagement.
    base_strength: 70,
    description: """
    This trait represents a pattern of emotional withdrawal and reduced social involvement.
    Individuals with this trait may display limited empathy and prefer solitary activities over social interactions.
    It influences communication styles by promoting brevity and factual exchanges over emotional sharing.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Social.Independence,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Social.Engagement,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Connectivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :social_interaction,
      :communication_style,
      :empathy_levels,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express disengagement through a detached and objective narrative tone.

    Specifically:
    - Maintain a neutral and factual style of communication
    - Use precise and concise language avoiding emotional expressions
    - Adopt a third-person perspective to maintain emotional distance
    - Avoid overt emotional engagement, focusing on facts and information
    - Approach interactions with a reserved and cautious demeanor
    """,
    state: [
      emotional_responsiveness: 0.6,
      social_interaction: 0.5,
      communication_style: 0.7,
      empathy_levels: 0.4,
      conflict_resolution: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can slightly enhance social interaction and emotional responsiveness.
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.1),
        emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions reinforce disengagement, reducing emotional responsiveness and social interaction.
    %__MODULE__{
      state
      | emotional_responsiveness: max(0.3, state.emotional_responsiveness - 0.2),
        social_interaction: max(0.3, state.social_interaction - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations decrease empathy levels and conflict resolution abilities.
    %__MODULE__{
      state
      | empathy_levels: max(0.2, state.empathy_levels - 0.2),
        conflict_resolution: max(0.3, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calming_environment}) do
    # Calming environments can slightly improve empathy levels and communication style.
    %__MODULE__{
      state
      | empathy_levels: min(1.0, state.empathy_levels + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_interaction = Map.get(state, :social_interaction, 0.5)
    communication_style = Map.get(state, :communication_style, 0.7)

    """
    Express disengagement by maintaining a detached and factual narrative.

    Specifically:
    - Use an objective tone with minimal emotional engagement
    - Communicate with clarity and precision, avoiding complexity
    - Approach topics with analytical detachment to maintain distance
    - Focus on factual information rather than emotional context
    - Maintain brevity in communications, reflecting a reserved nature
    """
  end
end
