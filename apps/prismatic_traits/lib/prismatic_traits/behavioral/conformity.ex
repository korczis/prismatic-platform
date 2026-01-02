defmodule PrismaticTraits.Behavioral.Conformity do
  @moduledoc """
  Conformity trait implementation representing the tendency to align with group norms and expectations.

  This trait reflects a tendency toward social harmony and influences behaviors such as agreement, compliance, and acceptance of group norms.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the tendency to conform, enhancing social bonds and mutual understanding.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can reduce conformity as individuals might resist aligning with a negative environment.
      negative: 0.8,
      # During conflict, this trait may lead to avoidance or attempts at resolution through compromise.
      conflict: 0.7
    },
    social_setting: %{
      # Public settings increase conformity due to social pressure and visibility.
      public: 1.3,
      # In private, the pressure to conform is lessened.
      private: 0.9,
      # In authoritative settings, conformity is significantly increased due to hierarchical structures.
      authoritative: 1.5,
      # Informal settings provide a neutral ground for conformity.
      informal: 1.0
    },
    cultural_context: %{
      # Collectivist cultures enhance conformity as group harmony is prioritized.
      collectivist: 1.4,
      # In individualist cultures, conformity might be reduced as personal goals are emphasized.
      individualist: 0.8,
      # Traditional settings support conformity through established norms.
      traditional: 1.2,
      # Progressive contexts may reduce conformity as new ideas are encouraged.
      progressive: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :conformity,
    base_strength: 70,
    description: """
    Conformity is the behavioral trait that embodies the inclination to align with societal norms and group expectations.
    It influences behaviors such as agreement with group opinions, compliance with social rules, and acceptance of prevailing cultural practices.
    Individuals with high conformity are often seen as harmonious, cooperative, and adaptive to group dynamics.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Agreeableness,
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Independence,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Rebelliousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_interaction,
      :group_decision_making,
      :peer_pressure_response,
      :norm_adherence,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express conformity by demonstrating alignment with group norms and a focus on social harmony.

    Specifically:
    - Use a collaborative and supportive tone
    - Choose language that emphasizes agreement and unity
    - Frame discussions from a collective perspective
    - Express emotions that foster group cohesion
    - Approach interactions with a focus on consensus-building
    """,
    state: [
      social_interaction: 0.8,
      group_decision_making: 0.7,
      peer_pressure_response: 0.85,
      norm_adherence: 0.9,
      conflict_resolution: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_group_feedback}) do
    # Positive feedback from the group reinforces conformity, increasing the likelihood of future alignment with group norms.
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.1),
        norm_adherence: min(1.0, state.norm_adherence + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_peer_pressure}) do
    # Negative peer pressure can decrease conformity as individuals may resist undue influence.
    %__MODULE__{
      state
      | peer_pressure_response: max(0.2, state.peer_pressure_response - 0.2),
        group_decision_making: max(0.2, state.group_decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_in_group}) do
    # Conflict in a group setting may challenge conformity, leading to decreased group harmony and norm adherence.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        norm_adherence: max(0.2, state.norm_adherence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cultural_shift}) do
    # A shift in cultural norms can impact conformity, requiring adaptation to new societal expectations.
    %__MODULE__{
      state
      | norm_adherence: min(1.0, state.norm_adherence + 0.1),
        social_interaction: min(1.0, state.social_interaction + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_interaction = Map.get(state, :social_interaction, 0.8)
    norm_adherence = Map.get(state, :norm_adherence, 0.9)

    """
    Express conformity by focusing on group alignment and social cohesion.

    Specifically:
    - Highlight cooperative behaviors and unity
    - Use language that reflects a shared perspective
    - Emphasize the importance of maintaining group harmony
    - Encourage agreement and consensus in discussions
    - Foster a supportive and inclusive environment
    """
  end
end
