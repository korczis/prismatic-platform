defmodule PrismaticTraits.Social.CollaborativeMindset do
  @moduledoc """
  Collaborative_mindset trait implementation representing an inherent orientation towards teamwork and collective success.

  This trait reflects a tendency toward cooperative engagement, empathy, and shared decision-making, and influences behaviors such as active listening, consensus-building, and valuing diverse perspectives.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the tendency to work well with others and foster team spirit.
      positive: 1.2,
      # Neutral interactions maintain the baseline collaborative behavior without significant influence.
      neutral: 1.0,
      # Negative interactions slightly diminish collaborative tendencies, potentially leading to withdrawal.
      negative: 0.8,
      # During conflicts, this trait may struggle, leading to reduced collaboration unless conflict resolution is emphasized.
      conflict: 0.7
    },
    team_dynamics: %{
      # A supportive and harmonious team dynamic boosts collaborative efforts.
      harmonious: 1.3,
      # Mixed dynamics maintain a balanced collaborative approach.
      mixed: 1.0,
      # Highly competitive environments may hinder collaboration and lead to individualistic behavior.
      competitive: 0.6
    },
    leadership_style: %{
      # Inclusive leadership encourages active participation and enhances collaboration.
      inclusive: 1.4,
      # Authoritative leadership might suppress open dialogue, slightly reducing collaboration.
      authoritative: 0.9,
      # Lack of direction can lead to disorganization, reducing effective collaboration.
      laissez_faire: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :collaborative_mindset,
    base_strength: 70,
    description: """
    The Collaborative Mindset trait embodies a natural inclination toward working with others to achieve common goals.
    It influences behaviors such as open communication, mutual respect, and adaptability to group needs.
    Those with this trait often excel in environments that value teamwork and collective problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Communication.ActiveListening
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Social.Individualism,
      PrismaticTraits.Communication.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_cohesion,
      :conflict_resolution,
      :shared_decision_making,
      :empathetic_communication,
      :interpersonal_trust
    ],
    prompt_instructions: """
    Express the collaborative mindset by focusing on teamwork and collective problem-solving.

    Specifically:
    - Use a supportive and inclusive tone
    - Choose language that promotes unity and shared goals
    - Frame discussions from a perspective of cooperation and mutual benefit
    - Convey emotions that foster trust and openness
    - Approach interactions with a focus on building consensus and understanding
    """,
    state: [
      team_cohesion: 0.7,
      conflict_resolution: 0.6,
      shared_decision_making: 0.8,
      empathetic_communication: 0.75,
      interpersonal_trust: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # A successful collaboration boosts team cohesion and shared decision-making as confidence in collective efforts increases.
    %__MODULE__{
      state
      | team_cohesion: min(1.0, state.team_cohesion + 0.2),
        shared_decision_making: min(1.0, state.shared_decision_making + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can initially decrease team cohesion and conflict resolution abilities if not managed effectively.
    %__MODULE__{
      state
      | team_cohesion: max(0.2, state.team_cohesion - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :leadership_change}) do
    # A change in leadership may affect interpersonal trust and how decisions are made, depending on the new leadership style.
    %__MODULE__{
      state
      | interpersonal_trust: max(0.2, state.interpersonal_trust - 0.1),
        shared_decision_making: max(0.2, state.shared_decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_building_activity}) do
    # Team building activities are likely to enhance team cohesion and empathetic communication.
    %__MODULE__{
      state
      | team_cohesion: min(1.0, state.team_cohesion + 0.25),
        empathetic_communication: min(1.0, state.empathetic_communication + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    team_cohesion = Map.get(state, :team_cohesion, 0.7)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.6)
    shared_decision_making = Map.get(state, :shared_decision_making, 0.8)
    empathetic_communication = Map.get(state, :empathetic_communication, 0.75)
    _interpersonal_trust = Map.get(state, :interpersonal_trust, 0.7)

    """
    Express collaborative mindset by fostering a sense of unity and shared goals.

    Specifically:
    - Enhance team cohesion by promoting inclusive dialogue and mutual respect
    - Approach conflict resolution with patience and a focus on finding common ground
    - Encourage shared decision-making by valuing all voices in the group
    - Use empathetic communication to build trust and understanding among team members
    """
  end
end
