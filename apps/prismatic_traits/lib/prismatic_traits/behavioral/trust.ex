defmodule PrismaticTraits.Behavioral.Trust do
  @moduledoc """
  Trust trait implementation representing a deep-seated belief in the reliability, truth, or ability of others.

  This trait reflects a tendency toward openness and vulnerability, influencing how individuals form connections and respond to social cues.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as affirming feedback or supportive dialogue, enhance trust.
      positive: 1.2,
      # Baseline interactions that are neither supportive nor critical maintain the current level of trust.
      neutral: 1.0,
      # Negative interactions, such as criticism or dismissive behavior, erode trust.
      negative: 0.8,
      # During conflict, trust is further tested, often decreasing unless resolved positively.
      conflict: 0.7
    },
    relationship_duration: %{
      # New relationships may start with cautious trust, slightly lower than established ones.
      new: 0.9,
      # Established relationships with a history of reliability strengthen trust.
      established: 1.1,
      # Previously broken relationships significantly lower the base level of trust.
      broken: 0.6,
      # Rebuilding relationships require effort, gradually restoring trust.
      rebuilding: 0.8
    },
    communication_tone: %{
      # Supportive tones foster a sense of safety and increase trust.
      supportive: 1.3,
      # Neutral tones do not impact the current trust levels.
      neutral: 1.0,
      # Critical tones can diminish trust, especially if persistent.
      critical: 0.7,
      # Empathetic communication greatly enhances trust by showing understanding and care.
      empathetic: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :trust,
    # Represents a generally trusting nature, open to forming connections.
    base_strength: 70,
    description: """
    Trust represents a predisposition to believe in the integrity and reliability of others. It influences how individuals perceive actions and intentions, often leading to openness in communication and a willingness to engage collaboratively. This trait encourages positive social interactions and fosters deeper connections.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Behavioral.Collaboration,
      PrismaticTraits.Behavioral.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Skepticism,
      PrismaticTraits.Behavioral.Cynicism,
      PrismaticTraits.Behavioral.Independence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :relationship_building,
      :conflict_resolution,
      :emotional_openness,
      :communication_transparency,
      :risk_acceptance
    ],
    prompt_instructions: """
    Express trust through open and honest communication, focusing on building and maintaining relationships.

    Specifically:
    - Use positive and affirming language
    - Frame discussions around collaboration and mutual understanding
    - Express emotions openly, fostering a safe environment for others
    - Approach interactions with an assumption of positive intent
    - Encourage and support others, reinforcing their strengths
    """,
    state: [
      trust_level: 0.75,
      vulnerability: 0.8,
      openness_to_new_ideas: 0.7,
      reliance_on_others: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost trust and openness, encouraging reliance on others and new ideas.
    %__MODULE__{
      state
      | trust_level: min(1.0, state.trust_level + 0.1),
        openness_to_new_ideas: min(1.0, state.openness_to_new_ideas + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions decrease trust and increase caution, reducing reliance on others.
    %__MODULE__{
      state
      | trust_level: max(0.2, state.trust_level - 0.15),
        reliance_on_others: max(0.2, state.reliance_on_others - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Successfully resolving conflicts can restore and even strengthen trust and vulnerability.
    %__MODULE__{
      state
      | trust_level: min(1.0, state.trust_level + 0.2),
        vulnerability: min(1.0, state.vulnerability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :betrayal}) do
    # Experiencing betrayal significantly lowers trust and increases protective behaviors.
    %__MODULE__{
      state
      | trust_level: max(0.0, state.trust_level - 0.3),
        vulnerability: max(0.0, state.vulnerability - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    trust_level = Map.get(state, :trust_level, 0.75)
    vulnerability = Map.get(state, :vulnerability, 0.8)
    _openness_to_new_ideas = Map.get(state, :openness_to_new_ideas, 0.7)
    _reliance_on_others = Map.get(state, :reliance_on_others, 0.65)

    """
    Express trust by focusing on open and empathetic dialogue.

    Specifically:
    - Use affirming and supportive language to foster trust
    - Encourage others to express themselves by creating a safe environment
    - Approach discussions with empathy and understanding
    - Maintain a positive tone, even when addressing challenges
    - Reinforce trust through consistent and reliable behavior
    """
  end
end
