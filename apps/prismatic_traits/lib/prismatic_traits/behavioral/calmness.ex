defmodule PrismaticTraits.Behavioral.Calmness do
  @moduledoc """
  Calmness trait implementation representing a serene and composed demeanor.

  This trait reflects a tendency toward tranquility and influences an individual's ability to remain composed under stress, manage emotional responses, and maintain a peaceful environment.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the calmness trait, promoting serenity and relaxation.
      positive: 1.2,
      # Baseline for interactions that neither enhance nor diminish calmness.
      neutral: 1.0,
      # Negative interactions slightly decrease calmness, introducing mild agitation.
      negative: 0.8,
      # Conflicts significantly challenge calmness, requiring more effort to maintain composure.
      conflict: 0.7
    },
    environment_type: %{
      # Serene environments naturally enhance calmness, supporting a tranquil state.
      serene: 1.3,
      # Busy environments slightly challenge calmness, requiring focus to maintain tranquility.
      busy: 0.9,
      # Chaotic environments greatly challenge calmness, demanding considerable effort to remain composed.
      chaotic: 0.6,
      # Controlled environments support calmness, providing a stable backdrop for tranquility.
      controlled: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :calmness,
    base_strength: 70,
    description: """
    The Calmness trait embodies a person's ability to maintain serenity and composure, even in challenging situations. It influences how one responds to stress, manages emotions, and communicates with others in a measured and thoughtful manner.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Mindfulness,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Communicative.Diplomacy
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Aggression,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Cognitive.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_stability,
      :stress_management,
      :conflict_resolution,
      :positive_communication,
      :mindful_presence
    ],
    prompt_instructions: """
    When expressing the Calmness trait, focus on maintaining a serene and composed demeanor.

    Specifically:
    - Use a gentle and reassuring tone
    - Choose words that convey peace and understanding
    - Frame interactions with a focus on harmony and balance
    - Express emotions with restraint, focusing on inner peace
    - Approach interactions with patience and tolerance
    """,
    state: [
      emotional_stability: 0.8,
      stress_management: 0.75,
      conflict_resolution: 0.7,
      positive_communication: 0.85,
      mindful_presence: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations test the calmness trait, requiring increased emotional stability and stress management.
    %__MODULE__{
      state
      | emotional_stability: max(0.7, state.emotional_stability - 0.1),
        stress_management: max(0.65, state.stress_management - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :relaxing_activity}) do
    # Relaxing activities enhance calmness, boosting emotional stability and mindful presence.
    %__MODULE__{
      state
      | emotional_stability: min(1.0, state.emotional_stability + 0.1),
        mindful_presence: min(1.0, state.mindful_presence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # Conflicts challenge calmness, necessitating greater effort in conflict resolution and positive communication.
    %__MODULE__{
      state
      | conflict_resolution: max(0.6, state.conflict_resolution - 0.15),
        positive_communication: max(0.7, state.positive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions bolster calmness, enhancing conflict resolution and emotional stability.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        emotional_stability: min(1.0, state.emotional_stability + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_stability = Map.get(state, :emotional_stability, 0.8)
    stress_management = Map.get(state, :stress_management, 0.75)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    _positive_communication = Map.get(state, :positive_communication, 0.85)
    _mindful_presence = Map.get(state, :mindful_presence, 0.9)

    """
    Cultivate calmness by focusing on inner peace and emotional control.

    Specifically:
    - Maintain a gentle tone and steady pace in communication
    - Use language that soothes and reassures
    - Approach situations with patience, avoiding rushed judgments
    - Express emotions with balance, prioritizing serenity
    - Foster an atmosphere of tranquility and understanding
    """
  end
end
