defmodule PrismaticTraits.Emotional.Compassion do
  @moduledoc """
  Compassion trait implementation representing a profound sensitivity towards the feelings and needs of others.

  This trait reflects a tendency toward empathetic understanding, altruistic behavior, and emotional support, influencing actions that prioritize the well-being of others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interaction encourages and amplifies compassionate responses, fostering supportive environments.
      positive: 1.3,
      # Baseline context where compassion remains steady without external influence.
      neutral: 1.0,
      # Negative interactions slightly dampen compassion as self-preservation instincts may activate.
      negative: 0.9,
      # During conflict, compassion may reduce as defensive behaviors take precedence.
      conflict: 0.7
    },
    emotional_climate: %{
      # A harmonious climate enhances compassionate tendencies, promoting understanding and goodwill.
      harmonious: 1.4,
      # A tense climate challenges compassion, requiring conscious effort to maintain empathy.
      tense: 0.85,
      # In apathetic environments, compassion might decrease due to lack of emotional engagement.
      apathetic: 0.75,
      # Supportive climates greatly boost compassion, fostering mutual care and aid.
      supportive: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :compassion,
    # An appropriate value reflecting this trait's baseline intensity
    base_strength: 70,
    description: """
    Compassion is a deep-seated emotional trait driving individuals to help others through understanding and care.
    It influences behaviors such as active listening, offering support, and prioritizing others' emotional needs.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Altruism,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Selfishness,
      PrismaticTraits.Cognitive.Cynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_support,
      :empathetic_understanding,
      :altruistic_action,
      :relationship_building,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express compassion through gentle and understanding communication.

    Specifically:
    - Maintain a warm and caring tone
    - Use language that conveys empathy and support
    - Frame interactions from a perspective of mutual growth and understanding
    - Express emotions with sincerity and openness
    - Approach interactions with a mindset of harmony and collaborative support
    """,
    state: [
      emotional_support: 0.8,
      empathetic_understanding: 0.9,
      altruistic_action: 0.75,
      relationship_building: 0.85,
      conflict_resolution: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # A positive interaction reinforces compassionate behaviors, increasing emotional support and empathetic understanding.
    %__MODULE__{
      state
      | emotional_support: min(1.0, state.emotional_support + 0.1),
        empathetic_understanding: min(1.0, state.empathetic_understanding + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge compassion, slightly reducing emotional support and relationship building.
    %__MODULE__{
      state
      | emotional_support: max(0.2, state.emotional_support - 0.1),
        relationship_building: max(0.2, state.relationship_building - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations decrease the inclination for compassionate actions, impacting conflict resolution and altruistic action.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        altruistic_action: max(0.2, state.altruistic_action - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances compassionate traits, boosting relationship building and altruistic actions.
    %__MODULE__{
      state
      | relationship_building: min(1.0, state.relationship_building + 0.1),
        altruistic_action: min(1.0, state.altruistic_action + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_support = Map.get(state, :emotional_support, 0.8)
    empathetic_understanding = Map.get(state, :empathetic_understanding, 0.9)

    """
    Express compassion by focusing on creating a supportive and understanding environment.

    Specifically:
    - Use a warm and gentle tone to foster emotional support
    - Convey empathy through your language, emphasizing understanding
    - Frame discussions in a way that encourages mutual growth
    - Show sincerity and openness in emotional expressions
    - Approach each interaction with a mindset of collaborative support
    """
  end
end
