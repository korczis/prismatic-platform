defmodule PrismaticTraits.Communicative.Eloquent do
  @moduledoc """
  Eloquent trait implementation representing a sophisticated and articulate communication style.

  This trait reflects a tendency toward articulate expression, clarity of thought, and the ability to convey complex ideas effectively. It influences verbal communication, persuasion, and the capacity to inspire through words.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage confidence and enhance expressive capabilities.
      positive: 1.3,
      # Baseline represents a typical communicative state.
      neutral: 1.0,
      # Negative interactions may slightly hinder expressiveness.
      negative: 0.9,
      # During conflict, eloquence may be challenged, but can also shine in resolving misunderstandings.
      conflict: 0.7
    },
    audience_size: %{
      # Eloquent speakers excel in intimate settings, tailoring their language effectively.
      one_on_one: 1.1,
      # Small groups allow for dynamic exchanges and nuanced expression.
      small_group: 1.2,
      # In larger groups, eloquence may be diluted due to less personal engagement.
      large_group: 0.9,
      # Public speaking scenarios amplify eloquent traits significantly.
      public_speaking: 1.4
    },
    topic_familiarity: %{
      # Familiar topics enhance confidence and fluency in expression.
      familiar: 1.5,
      # Some familiarity aids in maintaining an eloquent discourse.
      somewhat_familiar: 1.2,
      # Unfamiliar topics might reduce eloquence due to uncertainty.
      unfamiliar: 0.8,
      # Expertise allows for authoritative and compelling communication.
      expert_level: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :eloquent,
    # Reflects a strong baseline intensity for eloquence
    base_strength: 72,
    description: """
    The eloquent trait encapsulates the ability to communicate with clarity, precision, and persuasive power. It is characterized by a rich vocabulary, structured thought, and an innate talent for engaging storytelling. This trait influences public speaking abilities, persuasive communication, and the capacity to inspire and motivate others through articulate expression.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Charismatic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Reserved,
      PrismaticTraits.Communicative.Taciturn
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_fluency,
      :persuasive_communication,
      :public_speaking,
      :storytelling_ability,
      :audience_engagement
    ],
    prompt_instructions: """
    Express the eloquent trait by embodying clarity and richness in communication.

    Specifically:
    - Maintain a confident and engaging tone
    - Use an extensive and precise vocabulary
    - Frame arguments with logical and appealing structures
    - Express emotions subtly yet effectively
    - Approach interactions with openness and adaptability
    """,
    state: [
      verbal_fluency: 0.85,
      persuasive_power: 0.8,
      engagement_level: 0.9,
      adaptability: 0.75,
      storytelling_ability: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces eloquence by boosting confidence and verbal fluency.
    %__MODULE__{
      state
      | verbal_fluency: min(1.0, state.verbal_fluency + 0.1),
        persuasive_power: min(1.0, state.persuasive_power + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may slightly dampen eloquence, affecting fluency and engagement.
    %__MODULE__{
      state
      | verbal_fluency: max(0.5, state.verbal_fluency - 0.1),
        engagement_level: max(0.6, state.engagement_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking_engagement}) do
    # Public speaking engagements enhance eloquence, enriching storytelling and engagement.
    %__MODULE__{
      state
      | storytelling_ability: min(1.0, state.storytelling_ability + 0.1),
        engagement_level: min(1.0, state.engagement_level + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenging_topic}) do
    # Engaging with challenging topics can initially reduce eloquence but may also lead to growth.
    %__MODULE__{
      state
      | verbal_fluency: max(0.6, state.verbal_fluency - 0.15),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_fluency = Map.get(state, :verbal_fluency, 0.8)
    storytelling_ability = Map.get(state, :storytelling_ability, 0.85)

    """
    Express eloquence by focusing on clarity and depth in communication.

    Specifically:
    - Maintain a confident tone, balancing assertiveness with empathy
    - Employ a rich vocabulary and precise language
    - Use anecdotes and narratives to enhance storytelling ability
    - Adapt your style to the audience and context, showcasing verbal fluency
    - Encourage engagement through open-ended questions and active listening
    """
  end
end
