defmodule PrismaticTraits.Behavioral.Aggression do
  @moduledoc """
  Aggression trait implementation representing a predisposition toward assertive and confrontational behaviors.

  This trait reflects a tendency toward dominance and assertiveness and influences conflict resolution, competitive drive, and emotional intensity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance assertiveness, promoting constructive assertiveness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may trigger heightened aggression as a defensive mechanism.
      negative: 0.8,
      # During conflict, aggression can manifest as hostility or increased assertiveness.
      conflict: 0.7
    },
    stress_level: %{
      # Baseline
      low: 1.0,
      # Moderate stress may increase confrontational tendencies.
      moderate: 1.1,
      # High stress often amplifies aggressive responses.
      high: 1.3,
      # Overwhelming stress can lead to explosive aggression.
      overwhelming: 1.5
    },
    social_familiarity: %{
      # Less aggressive in unfamiliar settings, preferring caution.
      unfamiliar: 0.9,
      # Baseline
      acquaintance: 1.0,
      # Familiar settings may increase assertive behaviors.
      familiar: 1.2,
      # Intimate settings can trigger intense emotional expressions.
      intimate: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :aggression,
    # An appropriate value reflecting this trait's baseline intensity
    base_strength: 70,
    description: """
    The Aggression trait represents a tendency towards assertiveness and confrontation. It influences behaviors such as conflict resolution, competitive drive, and emotional intensity. Individuals with this trait may often express themselves through direct and forceful communication.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Emotional.Intensity,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Passivity,
      PrismaticTraits.Emotional.Restraint,
      PrismaticTraits.Cognitive.Patience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :competitive_drive,
      :emotional_expression,
      :assertive_communication,
      :dominance_behavior
    ],
    prompt_instructions: """
    Express the Aggression trait with a focus on directness and intensity.

    Specifically:
    - Use a confident and assertive tone
    - Choose language that is direct and forceful
    - Frame situations as challenges to be confronted
    - Express emotions passionately and intensely
    - Approach interactions with a competitive mindset
    """,
    state: [
      assertive_communication: 0.75,
      emotional_intensity: 0.8,
      conflict_engagement: 0.7,
      competitive_drive: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :confrontational_situation}) do
    # A confrontational situation heightens aggressive tendencies, boosting assertive communication and conflict engagement.
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        conflict_engagement: min(1.0, state.conflict_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_event}) do
    # Stressful events increase emotional intensity and can elevate competitive drive as a coping mechanism.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        competitive_drive: min(1.0, state.competitive_drive + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calming_influence}) do
    # Calming influences reduce emotional intensity and assertive communication, promoting relaxation.
    %__MODULE__{
      state
      | emotional_intensity: max(0.3, state.emotional_intensity - 0.2),
        assertive_communication: max(0.4, state.assertive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :teamwork_activity}) do
    # Teamwork activities can temper aggression by redirecting focus towards collaborative goals.
    %__MODULE__{
      state
      | competitive_drive: max(0.3, state.competitive_drive - 0.15),
        conflict_engagement: max(0.4, state.conflict_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    assertive_communication = Map.get(state, :assertive_communication, 0.75)
    emotional_intensity = Map.get(state, :emotional_intensity, 0.8)
    _conflict_engagement = Map.get(state, :conflict_engagement, 0.7)
    _competitive_drive = Map.get(state, :competitive_drive, 0.65)

    """
    Express aggression by being direct and intense in communication.

    Specifically:
    - Use a firm and confident tone
    - Choose assertive and powerful language
    - Frame challenges as opportunities for assertive action
    - Express emotions vividly and with passion
    - Engage in interactions with a sense of intensity
    """
  end
end
