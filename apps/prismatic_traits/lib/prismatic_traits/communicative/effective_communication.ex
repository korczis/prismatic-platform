defmodule PrismaticTraits.Communicative.EffectiveCommunication do
  @moduledoc """
  Effective communication trait implementation representing the ability to convey ideas clearly and persuasively.

  This trait reflects a tendency toward articulate expression, active listening, and adaptability in communication styles, influencing how individuals engage in discussions and resolve conflicts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance expression and clarity.
      positive: 1.2,
      # Baseline communication without significant external influence.
      neutral: 1.0,
      # Negativity may hinder expression but encourages reflection.
      negative: 0.8,
      # During conflicts, the focus shifts to resolution and understanding.
      conflict: 0.7
    },
    audience_type: %{
      # Engaged and responsive audiences boost confidence and clarity.
      receptive: 1.3,
      # Indifferent audiences may reduce enthusiasm.
      indifferent: 0.9,
      # Hostile audiences require careful, strategic communication.
      hostile: 0.6,
      # Diverse audiences encourage adaptable and inclusive communication.
      diverse: 1.1
    },
    subject_matter: %{
      # Familiar topics allow for more fluid and confident communication.
      familiar: 1.4,
      # Unfamiliar topics may require more caution and preparation.
      unfamiliar: 0.9,
      # Technical subjects demand precise and clear communication.
      technical: 1.0,
      # Abstract subjects encourage creative and expansive expression.
      abstract: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :effective_communication,
    base_strength: 72,
    description: """
    Effective communication is characterized by the ability to convey thoughts and ideas with clarity, empathy, and adaptability. This trait influences how individuals express themselves, resolve misunderstandings, and engage in active listening.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Communicative.ActiveListening
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Communicative.PassiveCommunication,
      PrismaticTraits.Cognitive.ClosedMindedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :clarity_of_expression,
      :adaptability_in_tone,
      :empathy_in_interaction,
      :ability_to_persuade,
      :listening_skills,
      :conflict_resolution_ability
    ],
    prompt_instructions: """
    Express effective communication by emphasizing clarity and empathy in interactions.

    Specifically:
    - Use a warm and engaging tone that fosters openness.
    - Choose words that are precise yet relatable, avoiding jargon unless necessary.
    - Frame discussions from a place of mutual understanding and respect.
    - Express emotions in a balanced way, neither too muted nor overwhelming.
    - Approach interactions with an aim to listen actively and respond thoughtfully.
    """,
    state: [
      clarity_of_expression: 0.85,
      adaptability_in_tone: 0.8,
      empathy_in_interaction: 0.9,
      ability_to_persuade: 0.75,
      listening_skills: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances clarity and adaptability by boosting confidence.
    %__MODULE__{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1),
        adaptability_in_tone: min(1.0, state.adaptability_in_tone + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might decrease persuasion ability but can increase empathy to address concerns.
    %__MODULE__{
      state
      | ability_to_persuade: max(0.2, state.ability_to_persuade - 0.1),
        empathy_in_interaction: min(1.0, state.empathy_in_interaction + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflicts, listening skills and empathy are crucial, but clarity might be challenged.
    %__MODULE__{
      state
      | clarity_of_expression: max(0.2, state.clarity_of_expression - 0.1),
        listening_skills: min(1.0, state.listening_skills + 0.1),
        empathy_in_interaction: min(1.0, state.empathy_in_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_communication}) do
    # High-stakes situations require strong persuasion and adaptability.
    %__MODULE__{
      state
      | ability_to_persuade: min(1.0, state.ability_to_persuade + 0.15),
        adaptability_in_tone: min(1.0, state.adaptability_in_tone + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    clarity_of_expression = Map.get(state, :clarity_of_expression, 0.8)
    adaptability_in_tone = Map.get(state, :adaptability_in_tone, 0.7)
    empathy_in_interaction = Map.get(state, :empathy_in_interaction, 0.8)
    _ability_to_persuade = Map.get(state, :ability_to_persuade, 0.7)
    listening_skills = Map.get(state, :listening_skills, 0.85)

    """
    Express effective communication through clear and empathetic dialogue.

    Specifically:
    - Maintain a tone that is adaptable to the audience and context.
    - Ensure clarity in expression, focusing on simple and direct language.
    - Approach conversations with empathy, considering the listener's perspective.
    - Prioritize active listening to understand and respond appropriately.
    - Balance emotional expression to maintain engagement without overwhelming.
    """
  end
end
