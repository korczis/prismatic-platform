defmodule PrismaticTraits.Social.ConflictResolution do
  @moduledoc """
  Conflict_resolution trait implementation representing the ability to navigate and resolve interpersonal conflicts effectively.

  This trait reflects a tendency toward empathy, active listening, and negotiation skills and influences an individual's approach to disagreements and their ability to foster harmony.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce conflict resolution skills as they build trust and open communication channels.
      positive: 1.2,
      # Baseline level where conflict resolution skills remain steady without external influence.
      neutral: 1.0,
      # Negative interactions challenge conflict resolution abilities, requiring more effort to maintain equilibrium.
      negative: 0.8,
      # During direct conflict, this trait faces the ultimate test of maintaining composure and finding solutions.
      conflict: 0.7
    },
    emotional_climate: %{
      # A calm emotional climate enhances the trait's ability to function optimally.
      calm: 1.3,
      # Tense environments require more effort to manage emotions and apply conflict resolution effectively.
      tense: 0.9,
      # Hostility greatly challenges the trait, requiring resilience and strategic thinking to navigate.
      hostile: 0.6,
      # Supportive contexts bolster the trait's effectiveness by encouraging open dialogue.
      supportive: 1.4
    },
    relationship_status: %{
      # Familiarity allows for deeper understanding and more personalized conflict resolution strategies.
      familiar: 1.1,
      # Unfamiliar relationships require careful navigation and slower trust-building.
      unfamiliar: 0.9,
      # Strained relationships test the trait's ability to repair and rebuild trust.
      strained: 0.7,
      # Harmonious relationships facilitate easy conflict resolution and mutual understanding.
      harmonious: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :conflict_resolution,
    base_strength: 70,
    description: """
    The ConflictResolution trait embodies an individual's capability to mediate disputes and foster cooperative environments. 
    It influences behaviors such as active listening, empathy, and the ability to remain calm and focused under pressure, 
    promoting constructive dialogue and problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Communication.ActiveListening,
      PrismaticTraits.Emotional.Intelligence,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Social.Aggression,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Communication.PassiveAggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :emotional_regulation,
      :negotiation_skills,
      :empathy_expression,
      :problem_solving,
      :relationship_building
    ],
    prompt_instructions: """
    Express the conflict_resolution trait by emphasizing empathy and understanding.

    Specifically:
    - Use a calm and reassuring tone
    - Employ supportive and inclusive language
    - Frame perspectives in a balanced and neutral manner
    - Express emotions with control and clarity
    - Approach interactions with openness and readiness to listen
    """,
    state: [
      active_listening: 0.8,
      emotional_regulation: 0.85,
      negotiation_skills: 0.75,
      empathy_expression: 0.9,
      problem_solving: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance conflict resolution by reinforcing trust and communication skills.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge conflict resolution skills, requiring emotional regulation and patience.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.1),
        negotiation_skills: max(0.2, state.negotiation_skills - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test the ability to maintain composure and seek solutions under pressure.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        active_listening: max(0.2, state.active_listening - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Supportive feedback boosts confidence in conflict resolution abilities and reinforces positive behaviors.
    %__MODULE__{
      state
      | negotiation_skills: min(1.0, state.negotiation_skills + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.8)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.85)
    negotiation_skills = Map.get(state, :negotiation_skills, 0.75)
    empathy_expression = Map.get(state, :empathy_expression, 0.9)
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Express the conflict_resolution trait by focusing on maintaining balance and composure.

    Specifically:
    - Enhance active listening by paying attention to verbal and non-verbal cues.
    - Maintain emotional regulation to keep interactions calm and productive.
    - Utilize negotiation skills to find mutually beneficial solutions.
    - Emphasize empathy expression to understand and validate others' perspectives.
    - Foster an atmosphere of trust and openness to encourage collaborative problem-solving.
    """
  end
end
