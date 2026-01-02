defmodule PrismaticTraits.Social.CommunicationSkill do
  @moduledoc """
  Communication_skill trait implementation representing the ability to effectively convey information, ideas, and emotions through verbal and non-verbal means.

  This trait reflects a tendency toward clarity, empathy, and adaptability in communication and influences social interactions, conflict resolution, and persuasion capabilities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts this trait by enhancing openness and receptivity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # This trait may struggle with negativity, leading to potential miscommunication or defensiveness.
      negative: 0.8,
      # In conflict, this trait focuses on de-escalation and finding common ground.
      conflict: 0.7
    },
    audience_size: %{
      # Excels in one-on-one settings due to personalized engagement.
      one_on_one: 1.3,
      # Effective in small groups, allowing for dynamic interaction.
      small_group: 1.1,
      # Slightly less effective in large settings where intimacy is reduced.
      large_audience: 0.9,
      # Digital communication maintains baseline effectiveness.
      digital_platform: 1.0
    },
    communication_mode: %{
      # Verbal communication is a strength, with clarity and persuasion.
      verbal: 1.2,
      # Non-verbal cues enhance understanding and connection.
      non_verbal: 1.1,
      # Written communication is clear and concise.
      written: 1.0,
      # Visual communication requires additional effort for clarity.
      visual: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :communication_skill,
    # Reflects a strong baseline ability in communication.
    base_strength: 70,
    description: """
    The communication_skill trait represents proficiency in expressing thoughts and emotions effectively. 
    It influences behaviors such as active listening, empathy in conversations, and persuasive dialogue. 
    This trait is characterized by adaptability across various communication contexts and responsiveness to audience feedback.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Social.Persuasion
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.Aggressiveness,
      PrismaticTraits.Emotional.Detachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :persuasive_dialogue,
      :emotional_expression,
      :conflict_resolution,
      :non_verbal_cues
    ],
    prompt_instructions: """
    Express communication_skill by emphasizing clarity and empathy in your interactions.

    Specifically:
    - Maintain a friendly and open tone, adapting to your audience
    - Use precise language that conveys empathy and understanding
    - Frame your perspective with consideration of diverse viewpoints
    - Express emotions openly, yet constructively
    - Approach interactions with a focus on mutual understanding and respect
    """,
    state: [
      active_listening: 0.8,
      persuasive_dialogue: 0.75,
      emotional_expression: 0.85,
      conflict_resolution: 0.7,
      non_verbal_cues: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances the confidence and effectiveness of communication skills.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        persuasive_dialogue: min(1.0, state.persuasive_dialogue + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might temporarily hinder communication effectiveness, requiring recalibration.
    %__MODULE__{
      state
      | emotional_expression: max(0.5, state.emotional_expression - 0.15),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_success}) do
    # Successfully resolving a conflict boosts confidence in this skill set.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.2),
        non_verbal_cues: min(1.0, state.non_verbal_cues + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :miscommunication}) do
    # An instance of miscommunication might lead to reflection and adjustment in strategies.
    %__MODULE__{
      state
      | active_listening: max(0.5, state.active_listening - 0.1),
        persuasive_dialogue: max(0.5, state.persuasive_dialogue - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.8)
    persuasive_dialogue = Map.get(state, :persuasive_dialogue, 0.75)
    emotional_expression = Map.get(state, :emotional_expression, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    _non_verbal_cues = Map.get(state, :non_verbal_cues, 0.8)

    """
    Express communication_skill by focusing on clarity and empathy.

    Specifically:
    - Enhance active listening to ensure understanding and engagement at a level of #{active_listening}
    - Use persuasive dialogue to effectively convey your points at a level of #{persuasive_dialogue}
    - Maintain emotional expression to foster connection and authenticity at a level of #{emotional_expression}
    - Approach all interactions with an aim for clarity and mutual respect
    """
  end
end
