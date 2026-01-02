defmodule PrismaticTraits.Communication.PersuasiveCommunication do
  @moduledoc """
  Persuasive_communication trait implementation representing the ability to influence others effectively through communication.

  This trait reflects a tendency toward articulate expression, strategic messaging, and emotional appeal, influencing others' perceptions, decisions, and actions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, persuasive communication thrives, enhancing influence and receptivity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Persuasive communication may struggle with negativity, needing to overcome resistance.
      negative: 0.8,
      # During conflict, persuasive communication might face challenges in maintaining influence.
      conflict: 0.7
    },
    audience_size: %{
      # One-on-one settings enhance the ability to tailor messages and connect emotionally.
      one_on_one: 1.3,
      # Small groups allow for some personalization and engagement.
      small_group: 1.1,
      # Larger audiences can dilute the personal touch of persuasive communication.
      large_audience: 0.9,
      # Mass media settings limit feedback and personal engagement, reducing persuasive impact.
      mass_media: 0.7
    },
    emotional_state: %{
      # A calm emotional state enhances clarity and strategic thinking.
      calm: 1.2,
      # Anxiety may hinder clear expression and focus.
      anxious: 0.9,
      # Excitement can boost energy and engagement, though it may require focus.
      excited: 1.1,
      # Frustration can cloud judgment and reduce persuasive effectiveness.
      frustrated: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communication,
    category: :persuasive_communication,
    # Reflects a strong baseline intensity for persuasive abilities
    base_strength: 75,
    description: """
    Persuasive communication is characterized by the ability to effectively influence others through strategic messaging and emotional appeal.
    It influences behaviors such as negotiation, leadership, and motivation by leveraging articulate expression and empathy.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Reservedness,
      PrismaticTraits.Communication.DirectCommunication
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :negotiation_skills,
      :empathy_expression,
      :strategic_messaging,
      :emotional_influence,
      :audience_engagement
    ],
    prompt_instructions: """
    Express persuasive communication by focusing on clarity, emotional resonance, and strategic messaging.

    Specifically:
    - Use a confident and engaging tone
    - Choose impactful and relatable language
    - Frame messages to align with audience values and beliefs
    - Express emotions authentically to build trust
    - Approach interactions with empathy and understanding
    """,
    state: [
      negotiation_skills: 0.8,
      empathy_expression: 0.85,
      strategic_messaging: 0.9,
      emotional_influence: 0.75,
      audience_engagement: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence and effectiveness in persuasive communication.
    %__MODULE__{
      state
      | negotiation_skills: min(1.0, state.negotiation_skills + 0.1),
        audience_engagement: min(1.0, state.audience_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can challenge persuasive communication, necessitating adjustments.
    %__MODULE__{
      state
      | negotiation_skills: max(0.2, state.negotiation_skills - 0.1),
        emotional_influence: max(0.2, state.emotional_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may impede persuasive abilities, needing resolution skills.
    %__MODULE__{
      state
      | strategic_messaging: max(0.2, state.strategic_messaging - 0.15),
        empathy_expression: max(0.2, state.empathy_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_persuasion}) do
    # Success in persuasion strengthens confidence and skill in future interactions.
    %__MODULE__{
      state
      | negotiation_skills: min(1.0, state.negotiation_skills + 0.2),
        emotional_influence: min(1.0, state.emotional_influence + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    negotiation_skills = Map.get(state, :negotiation_skills, 0.8)
    empathy_expression = Map.get(state, :empathy_expression, 0.85)
    strategic_messaging = Map.get(state, :strategic_messaging, 0.9)

    """
    Demonstrate persuasive communication by emphasizing strategic messaging and empathy.

    Specifically:
    - Use a confident tone with a focus on negotiation and compromise
    - Highlight empathy by addressing audience concerns and emotions
    - Craft messages that are strategic and tailored to audience expectations
    - Engage with clarity and purpose, ensuring messages are impactful
    """
  end
end
