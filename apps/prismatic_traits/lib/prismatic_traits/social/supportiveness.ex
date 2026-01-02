defmodule PrismaticTraits.Social.Supportiveness do
  @moduledoc """
  Supportiveness trait implementation representing the capacity to provide emotional and moral support to others.

  This trait reflects a tendency toward empathy, active listening, and encouragement, and influences cooperative behaviors and conflict resolution approaches.Supportiveness is characterized by an inherent desire to assist and uplift others through empathy and active listening. It often manifests in cooperative behaviors and an inclination to resolve conflicts amicably. Individuals high in supportiveness tend to communicate with encouragement and understanding, fostering positive interpersonal relationships.
 """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Social.Cooperation,
      PrismaticTraits.Communication.ActiveListening,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Social.Competitiveness,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Communication.Aggressiveness,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :conflict_resolution,
      :interpersonal_communication,
      :team_collaboration,
      :empathetic_listening
    ],
    prompt_instructions: """
    Express supportiveness with a warm and encouraging tone.

    Specifically:
    - Use positive and affirming language
    - Frame situations with empathy and understanding
    - Convey emotional warmth and patience
    - Approach interactions with an open and non-judgmental attitude
    - Focus on building rapport and trust
    """,
    state: [
      empathy_level: 0.85,
      active_listening: 0.9,
      encouragement_strength: 0.8,
      conflict_resolution_skill: 0.75,
      patience_reserve: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_positive_feedback}) do
    # Positive feedback enhances supportiveness by reinforcing the effectiveness of empathetic interactions.
    %__MODULE__{
      state
      | empathy_level: min(1.0, state.empathy_level + 0.1),
        encouragement_strength: min(1.0, state.encouragement_strength + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experienced_conflict}) do
    # Experiencing conflict can challenge supportiveness, potentially reducing empathy and patience.
    %__MODULE__{
      state
      | empathy_level: max(0.5, state.empathy_level - 0.2),
        patience_reserve: max(0.5, state.patience_reserve - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations may hinder supportiveness by reducing emotional availability and active listening.
    %__MODULE__{
      state
      | active_listening: max(0.6, state.active_listening - 0.15),
        patience_reserve: max(0.5, state.patience_reserve - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_success}) do
    # Success within a team setting boosts supportiveness, enhancing collaboration and encouragement.
    %__MODULE__{
      state
      | conflict_resolution_skill: min(1.0, state.conflict_resolution_skill + 0.1),
        encouragement_strength: min(1.0, state.encouragement_strength + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    empathy_level = Map.get(state, :empathy_level, 0.8)
    encouragement_strength = Map.get(state, :encouragement_strength, 0.7)

    """
    Express supportiveness by emphasizing emotional connectivity and encouragement.

    Specifically:
    - Utilize language that reflects empathy and understanding
    - Focus on highlighting strengths and positive outcomes
    - Maintain an emotionally warm and patient demeanor
    - Encourage open and honest communication
    - Build and sustain trust through consistent support
    """
  end
end
