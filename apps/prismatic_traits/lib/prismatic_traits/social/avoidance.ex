defmodule PrismaticTraits.Social.Avoidance do
  @moduledoc """
  Avoidance trait implementation representing a predisposition to shy away from social interactions and confrontations.

  This trait reflects a tendency toward self-preservation and caution in social settings and influences behaviors such as reluctance to engage, preference for solitude, and withdrawal from unfamiliar or uncomfortable situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may encourage slight openness but remain cautious.
      positive: 1.1,
      # Baseline, as neutral encounters neither encourage nor discourage avoidance.
      neutral: 1.0,
      # Negative encounters reinforce avoidance, leading to increased withdrawal.
      negative: 0.7,
      # Conflicts significantly boost the avoidance response, maximizing withdrawal.
      conflict: 0.6
    },
    social_setting: %{
      # Crowded environments amplify avoidance, encouraging retreat.
      crowded: 0.75,
      # Familiar settings may ease avoidance slightly, promoting comfort.
      familiar: 1.05,
      # Unfamiliar settings trigger stronger avoidance responses due to uncertainty.
      unfamiliar: 0.65,
      # Intimate settings might reduce avoidance marginally but largely remain cautious.
      intimate: 0.9
    },
    emotional_tone: %{
      # Supportive tones can moderately lessen avoidance, fostering engagement.
      supportive: 1.15,
      # Indifference maintains the baseline avoidance response.
      indifferent: 1.0,
      # Criticism heightens avoidance, reinforcing a need for distance.
      critical: 0.7,
      # Empathy can significantly reduce avoidance, encouraging interaction.
      empathetic: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :avoidance,
    base_strength: 70,
    description: """
    The Avoidance trait manifests as a proclivity for minimizing social exposure and avoiding potential conflicts. 
    Individuals with this trait often prefer solitary activities, exhibit reserved communication, and strategically withdraw from stressful social environments. This behavior is driven by a need for safety and self-preservation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Caution
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extraversion,
      PrismaticTraits.Emotional.Aggression,
      PrismaticTraits.Cognitive.Adventurousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :stress_management,
      :social_engagement,
      :conflict_resolution,
      :emotional_responsiveness
    ],
    prompt_instructions: """
    Express the Avoidance trait by focusing on cautious communication and a reserved demeanor.

    Specifically:
    - Use a tone that is introspective and reserved
    - Opt for indirect language that avoids confrontation
    - Frame interactions from a perspective of safety and caution
    - Express emotions with subtlety and restraint
    - Approach interactions with a focus on minimizing exposure and maintaining comfort
    """,
    state: [
      social_engagement: 0.4,
      stress_handling: 0.6,
      emotional_responsiveness: 0.5,
      conflict_avoidance: 0.8,
      communication_style: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions slightly enhance social engagement and emotional openness.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reduces social engagement and increases conflict avoidance.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.15),
        conflict_avoidance: min(1.0, state.conflict_avoidance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations dramatically increase the need for conflict avoidance.
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.2),
        stress_handling: max(0.2, state.stress_handling - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance stress management and emotional responsiveness.
    %__MODULE__{
      state
      | stress_handling: min(1.0, state.stress_handling + 0.15),
        emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_engagement = Map.get(state, :social_engagement, 0.4)
    conflict_avoidance = Map.get(state, :conflict_avoidance, 0.8)
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.5)

    """
    Display avoidance by emphasizing cautious engagement and thoughtful communication.

    Specifically:
    - Maintain a reserved yet open-ended tone
    - Use language that avoids direct confrontation, promoting a safe discourse
    - Highlight perspectives that prioritize emotional safety and distance
    - Express emotions with measured calmness and restraint
    - Engage in interactions with an emphasis on personal comfort and security
    """
  end
end
