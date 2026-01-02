defmodule PrismaticTraits.Behavioral.Sociable do
  @moduledoc """
  Sociable trait implementation representing an inherent desire for interaction and connection.

  This trait reflects a tendency toward engaging with others, maintaining relationships, and influences behaviors such as communication approach, empathy in interactions, and response to social stimuli.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost sociability, enhancing engagement and openness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Sociable individuals may withdraw slightly or become more reserved after negative interactions.
      negative: 0.8,
      # In conflict, sociability may decrease as the focus shifts to resolution or avoidance.
      conflict: 0.7
    },
    social_setting: %{
      # Thrives in group settings, drawing energy and enthusiasm from others.
      group: 1.3,
      # Enjoys one-on-one interactions, allowing for deeper connections.
      one_on_one: 1.1,
      # Slightly reduced in unfamiliar settings, but still seeks interaction.
      unfamiliar: 0.9,
      # Sociability is minimized in solitary settings.
      solitary: 0.6
    },
    communication_style: %{
      # Prefers verbal communication for its immediacy and richness.
      verbal: 1.4,
      # Uses non-verbal cues to complement interactions.
      non_verbal: 1.1,
      # Written communication is less preferred, though still viable.
      written: 0.9,
      # Baseline for digital interactions.
      digital: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :sociable,
    # Reflects a strong baseline intensity for seeking social interaction
    base_strength: 70,
    description: """
    The Sociable trait embodies a strong inclination towards engaging with others and forming connections. 
    Individuals with this trait are naturally drawn to social settings and often exhibit behaviors that facilitate communication and empathy. 
    This trait influences how one navigates social environments and manages interpersonal relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpathicUnderstanding,
      PrismaticTraits.Behavioral.TeamPlayer,
      PrismaticTraits.Emotional.Optimistic
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Introverted,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Behavioral.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_effectiveness,
      :relationship_building,
      :empathy_expression,
      :collaborative_work,
      :conflict_resolution
    ],
    prompt_instructions: """
    When expressing the Sociable trait, focus on fostering connection and engagement in interactions.

    Specifically:
    - Use a warm and inviting tone to encourage openness
    - Choose inclusive language that promotes group involvement
    - Frame perspectives from a communal or collective viewpoint
    - Express emotions openly to build rapport
    - Approach interactions with a collaborative mindset
    """,
    state: [
      communication_effectiveness: 0.75,
      relationship_building: 0.8,
      empathy_expression: 0.7,
      collaborative_work: 0.85,
      conflict_resolution: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do
    # Social gatherings enhance sociability by increasing engagement and connection.
    %__MODULE__{
      state
      | communication_effectiveness: min(1.0, state.communication_effectiveness + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can reduce sociability as focus shifts to conflict resolution.
    %__MODULE__{
      state
      | empathy_expression: max(0.2, state.empathy_expression - 0.1),
        conflict_resolution: max(0.2, state.conflict_resolution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :one_on_one_interaction}) do
    # One-on-one interactions enhance relationship building and empathy.
    %__MODULE__{
      state
      | relationship_building: min(1.0, state.relationship_building + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_time}) do
    # Solitary time decreases sociability as it limits social engagement opportunities.
    %__MODULE__{
      state
      | communication_effectiveness: max(0.2, state.communication_effectiveness - 0.15),
        collaborative_work: max(0.2, state.collaborative_work - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    communication_effectiveness = Map.get(state, :communication_effectiveness, 0.75)
    relationship_building = Map.get(state, :relationship_building, 0.8)
    empathy_expression = Map.get(state, :empathy_expression, 0.7)
    collaborative_work = Map.get(state, :collaborative_work, 0.85)

    """
    To express sociability, aim to maximize engagement and connection in your interactions.

    Specifically:
    - Maintain a high level of communication effectiveness by being clear and engaging
    - Focus on relationship building by showing genuine interest in others
    - Express empathy openly to foster trust and understanding
    - Emphasize collaborative work by encouraging team synergy and cooperation
    """
  end
end
