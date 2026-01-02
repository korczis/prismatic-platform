defmodule PrismaticTraits.Behavioral.Trust do
  @moduledoc """
  Trust trait implementation representing a deep-seated belief in the reliability, truth, or ability of others.

  This trait reflects a tendency toward openness and vulnerability, influencing how individuals form connections and respond to social cues.Trust represents a predisposition to believe in the integrity and reliability of others. It influences how individuals perceive actions and intentions, often leading to openness in communication and a willingness to engage collaboratively. This trait encourages positive social interactions and fosters deeper connections.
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
