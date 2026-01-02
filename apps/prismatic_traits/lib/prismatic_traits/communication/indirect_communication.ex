defmodule PrismaticTraits.Communication.IndirectCommunication do
  @moduledoc """
  Indirect_communication trait implementation representing a style of conveying messages in a subtle and non-explicit manner.

  This trait reflects a tendency toward nuanced expression and influences behaviors such as conflict avoidance, diplomacy, and sensitivity to social dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances the ability to read between the lines and respond empathetically.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative scenarios, the trait may lead to increased caution and indirectness to avoid escalation.
      negative: 0.9,
      # During conflict, the trait manifests as evasiveness or avoidance, potentially hindering direct resolution.
      conflict: 0.7
    },
    emotional_tone: %{
      # When the emotional tone is supportive, indirect communication thrives, enhancing rapport and understanding.
      supportive: 1.4,
      # Baseline
      indifferent: 1.0,
      # Aggressive tones suppress this trait, leading to withdrawal or passive resistance.
      aggressive: 0.6,
      # Conciliatory tones amplify the trait's ability to mediate and soothe tensions.
      conciliatory: 1.2
    },
    communication_medium: %{
      # In face-to-face interactions, indirect cues are more effectively conveyed and interpreted.
      face_to_face: 1.2,
      # Written communication may limit the trait's effectiveness due to lack of non-verbal cues.
      written: 0.9,
      # Baseline for digital communication like emails or chats.
      digital: 1.0,
      # Telephonic interaction allows for vocal tone to assist in indirect messaging.
      telephonic: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communication,
    category: :indirect_communication,
    # Reflects a moderate to strong baseline intensity for indirect communication
    base_strength: 70,
    description: """
    Indirect communication is characterized by the conveyance of information through suggestion, implication, and non-verbal cues, rather than explicit statements.
    This trait influences behaviors such as diplomatic negotiation, understanding unspoken needs, and navigating complex social situations with subtlety.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Diplomacy,
      PrismaticTraits.Perceptual.PatternRecognition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Communication.DirectCommunication,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Social.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :social_perception,
      :emotional_expression,
      :negotiation_tactics,
      :relationship_building
    ],
    prompt_instructions: """
    To express the indirect_communication trait, focus on subtleties and implied meanings.

    Specifically:
    - Use a thoughtful and non-confrontational tone
    - Choose words that are suggestive rather than definitive
    - Frame perspectives with an emphasis on mutual understanding and harmony
    - Express emotions with restraint, favoring calm and composure
    - Approach interactions with a focus on listening and observing
    """,
    state: [
      subtlety: 0.8,
      empathy: 0.85,
      ambiguity_tolerance: 0.75,
      diplomacy: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances the trait's subtlety and empathy, encouraging more nuanced communication.
    %__MODULE__{
      state
      | subtlety: min(1.0, state.subtlety + 0.1),
        empathy: min(1.0, state.empathy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may reduce subtlety and diplomacy as the trait struggles to maintain indirectness.
    %__MODULE__{
      state
      | subtlety: max(0.2, state.subtlety - 0.2),
        diplomacy: max(0.3, state.diplomacy - 0.25)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments bolster empathy and diplomacy, reinforcing indirect communication.
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.15),
        diplomacy: min(1.0, state.diplomacy + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :direct_challenge}) do
    # Direct challenges can diminish ambiguity tolerance, as the trait is pushed toward clarity.
    %__MODULE__{
      state
      | ambiguity_tolerance: max(0.3, state.ambiguity_tolerance - 0.3)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    subtlety = Map.get(state, :subtlety, 0.7)
    _empathy = Map.get(state, :empathy, 0.7)
    diplomacy = Map.get(state, :diplomacy, 0.7)

    """
    Express indirect communication by focusing on the nuances of language and behavior.

    Specifically:
    - Maintain a balanced and composed tone, avoiding direct confrontation
    - Use suggestive language to convey deeper meanings and foster understanding
    - Prioritize diplomatic approaches, especially in sensitive situations
    - Remain adaptable and open to various interpretations
    - Listen attentively and respond with empathy to foster connection
    """
  end
end
