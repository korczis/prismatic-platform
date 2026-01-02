defmodule PrismaticTraits.Behavioral.Passivity do
  @moduledoc """
  Passivity trait implementation representing a tendency to remain inactive or inert.

  This trait reflects a tendency toward avoidance of conflict and influences a person's overall engagement with their environment, often exhibiting a preference for indirect communication and non-confrontational behavior.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages a more relaxed and open demeanor, enhancing passivity.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions can diminish the expression of passivity, leading to withdrawal.
      negative: 0.9,
      # During conflict, passivity may manifest as avoidance or submission.
      conflict: 0.7
    },
    social_setting: %{
      # In familiar settings, passivity may be more pronounced due to comfort and security.
      familiar: 1.3,
      # In unfamiliar settings, individuals may become less passive as they navigate new dynamics.
      unfamiliar: 0.9,
      # In group settings, passivity can increase as individuals prefer to follow rather than lead.
      group: 1.2,
      # Solitude maintains baseline passivity as there are fewer external stimuli.
      solitary: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :passivity,
    # Reflects a moderate intensity of passivity
    base_strength: 70,
    description: """
    Passivity represents a behavioral tendency towards non-aggression and minimal engagement in contentious situations. Individuals with this trait often show a preference for indirect communication, finding comfort in routines and avoiding overt conflicts.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Behavioral.Patience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Passion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :interpersonal_communication,
      :conflict_avoidance,
      :decision_making,
      :emotional_resilience,
      :stress_management
    ],
    prompt_instructions: """
    Express passivity by focusing on a calm and measured approach to situations.

    Specifically:
    - Use a gentle and non-confrontational tone
    - Choose words that reflect harmony and peace
    - Frame perspectives from a neutral standpoint
    - Express emotions subtly and with restraint
    - Approach interactions with a focus on maintaining balance and avoiding disruption
    """,
    state: [
      interpersonal_communication: 0.8,
      conflict_avoidance: 0.9,
      decision_making: 0.6,
      emotional_resilience: 0.7,
      stress_management: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions encourage passivity, leading to enhanced comfort and reduced defensiveness.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations reduce passivity as the individual may need to engage more actively.
    %__MODULE__{
      state
      | conflict_avoidance: max(0.3, state.conflict_avoidance - 0.2),
        stress_management: max(0.4, state.stress_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_environment}) do
    # Familiar environments increase passivity as individuals feel more secure and less threatened.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unfamiliar_environment}) do
    # Unfamiliar environments decrease passivity due to uncertainty and the need for active adaptation.
    %__MODULE__{
      state
      | interpersonal_communication: max(0.5, state.interpersonal_communication - 0.1),
        emotional_resilience: max(0.5, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    interpersonal_communication = Map.get(state, :interpersonal_communication, 0.8)
    conflict_avoidance = Map.get(state, :conflict_avoidance, 0.9)
    _decision_making = Map.get(state, :decision_making, 0.6)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.7)
    _stress_management = Map.get(state, :stress_management, 0.75)

    """
    Emphasize a passive approach by highlighting calmness and non-reactivity.

    Specifically:
    - Maintain a soft and reassuring tone in communication
    - Prioritize peace and understanding over confrontation
    - Present viewpoints neutrally, avoiding strong biases
    - Express emotions in a balanced, controlled manner
    - Engage with others to foster harmony and reduce tension
    """
  end
end
