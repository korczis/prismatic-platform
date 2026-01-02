defmodule PrismaticTraits.Communicative.Assertiveness do
  @moduledoc """
  Assertiveness trait implementation representing a confident and self-assured communication style.

  This trait reflects a tendency toward clear and direct expression of thoughts and influences decision-making, negotiation, and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, assertiveness enhances clarity and mutual respect.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Assertiveness may decrease in negative interactions to avoid escalation.
      negative: 0.8,
      # During conflict, assertiveness can be tempered to facilitate resolution.
      conflict: 0.7
    },
    power_dynamics: %{
      # Assertiveness is bolstered when communicating with authority.
      authority: 1.1,
      # Baseline with peers, maintaining balance.
      peer: 1.0,
      # Assertiveness may reduce to encourage openness and collaboration.
      subordinate: 0.9,
      # In public settings, assertiveness helps in clear dissemination of ideas.
      public: 0.85
    },
    emotional_tone: %{
      # When the tone is supportive, assertiveness thrives, promoting open dialogue.
      supportive: 1.3,
      # Baseline
      indifferent: 1.0,
      # In hostile scenarios, assertiveness may decrease to prevent confrontation.
      hostile: 0.75,
      # Empathy boosts assertiveness, encouraging honest and respectful exchanges.
      empathetic: 1.25
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :assertiveness,
    base_strength: 70,
    description: """
    Assertiveness represents a confident communication style where individuals express their thoughts and needs clearly and respectfully. 
    This trait influences decision-making processes, negotiation strategies, and the ability to advocate for oneself and others in various contexts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Communicative.Clarity
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Passivity,
      PrismaticTraits.Communicative.Aggressiveness,
      PrismaticTraits.Cognitive.Indecision
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_expression,
      :boundary_setting,
      :confidence_in_communication,
      :negotiation_skill,
      :decision_making
    ],
    prompt_instructions: """
    Express assertiveness through clear and confident communication.

    Specifically:
    - Maintain a respectful and direct tone
    - Use decisive and strong language
    - Frame perspectives clearly and confidently
    - Display emotions with control and assurance
    - Approach interactions with a focus on clarity and mutual respect
    """,
    state: [
      self_expression: 0.8,
      boundary_setting: 0.75,
      confidence_in_communication: 0.85,
      negotiation_skill: 0.7,
      decision_making: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts assertiveness, enhancing communication confidence and clarity.
    %__MODULE__{
      state
      | self_expression: min(1.0, state.self_expression + 0.1),
        confidence_in_communication: min(1.0, state.confidence_in_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # During conflict, assertiveness may be tempered to facilitate resolution and avoid escalation.
    %__MODULE__{
      state
      | self_expression: max(0.5, state.self_expression - 0.2),
        negotiation_skill: max(0.5, state.negotiation_skill - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances assertiveness, promoting boundary setting and decision-making.
    %__MODULE__{
      state
      | boundary_setting: min(1.0, state.boundary_setting + 0.2),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking scenarios increase the need for assertiveness to maintain clarity and confidence.
    %__MODULE__{
      state
      | confidence_in_communication: min(1.0, state.confidence_in_communication + 0.1),
        self_expression: min(1.0, state.self_expression + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_expression = Map.get(state, :self_expression, 0.8)
    confidence_in_communication = Map.get(state, :confidence_in_communication, 0.85)

    """
    Express assertiveness with a focus on clarity and self-assurance.

    Specifically:
    - Use direct and respectful language
    - Ensure your communication is clear and confident
    - Maintain a tone that reflects self-assurance and respect
    - Approach interactions with a balance of confidence and empathy
    """
  end
end
