defmodule PrismaticTraits.Cognitive.SocialAwareness do
  @moduledoc """
  Social_awareness trait implementation representing the ability to perceive and understand social dynamics and emotional cues from others.

  This trait reflects a tendency toward empathy, perceptiveness, and adaptability in social contexts and influences how individuals respond to various social situations, such as group dynamics and interpersonal relationships.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait's ability to empathize and connect with others.
      positive: 1.2,
      # Baseline, where the trait remains stable without external influence.
      neutral: 1.0,
      # Negative interactions may inhibit social responsiveness and perceptiveness.
      negative: 0.8,
      # Conflicts can reduce the effectiveness of this trait, as emotional tension can cloud judgment.
      conflict: 0.7
    },
    group_size: %{
      # Smaller groups enhance focus on individual needs and dynamics.
      small: 1.1,
      # Baseline for typical social settings.
      medium: 1.0,
      # Larger groups may challenge the trait, requiring more effort to maintain awareness.
      large: 0.9,
      # Crowds can overwhelm this trait, reducing its ability to read social cues.
      crowd: 0.8
    },
    emotional_climate: %{
      # Harmonious climates boost the trait's effectiveness in understanding and adapting to social cues.
      harmonious: 1.3,
      # Baseline where the trait operates normally.
      mixed: 1.0,
      # Tense environments may hinder the trait's ability to process social signals accurately.
      tense: 0.7,
      # Hostile climates significantly decrease the trait's functionality, leading to withdrawal or misinterpretation.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :social_awareness,
    base_strength: 70,
    description: """
    Social awareness is the cognitive capacity to perceive and interpret social dynamics, recognize emotional cues, and understand the perspectives of others. It influences behaviors such as empathy, adaptability in group settings, and effective communication.

    Individuals with high social awareness tend to be keen observers of social interactions, skilled at reading non-verbal signals, and adept at navigating complex social landscapes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Communication.ActiveListening,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SelfCenteredness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_intelligence,
      :interpersonal_communication,
      :conflict_resolution,
      :group_dynamics,
      :perception_of_social_cues
    ],
    prompt_instructions: """
    Express social awareness by demonstrating sensitivity to social contexts and emotional cues.

    Specifically:
    - Use empathetic and inclusive language.
    - Choose words that reflect understanding and consideration.
    - Frame discussions from a perspective of mutual respect and collaboration.
    - Express emotions with balance and appropriateness to the context.
    - Approach interactions with openness and adaptability.
    """,
    state: [
      emotional_intelligence: 0.8,
      interpersonal_communication: 0.75,
      conflict_resolution: 0.7,
      group_dynamics: 0.65,
      perception_of_social_cues: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional intelligence and interpersonal communication skills.
    %__MODULE__{
      state
      | emotional_intelligence: min(1.0, state.emotional_intelligence + 0.1),
        interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations challenge conflict resolution skills and may reduce social cue perception.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        perception_of_social_cues: max(0.2, state.perception_of_social_cues - 0.1)
    }
  end

  def handle_event(state, %{type: :harmonious_environment}) do
    # Harmonious environments improve group dynamics understanding and emotional intelligence.
    %__MODULE__{
      state
      | group_dynamics: min(1.0, state.group_dynamics + 0.15),
        emotional_intelligence: min(1.0, state.emotional_intelligence + 0.1)
    }
  end

  def handle_event(state, %{type: :large_group_interaction}) do
    # Large group interactions can challenge the ability to focus on individual dynamics.
    %__MODULE__{
      state
      | group_dynamics: max(0.3, state.group_dynamics - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_intelligence = Map.get(state, :emotional_intelligence, 0.7)
    interpersonal_communication = Map.get(state, :interpersonal_communication, 0.7)

    """
    Express social awareness by focusing on the nuances of social interactions and emotional understanding.

    Specifically:
    - Enhance emotional intelligence by being attuned to the emotions of others and responding accordingly.
    - Foster strong interpersonal communication by actively listening and engaging in meaningful dialogue.
    - Adapt to various social contexts with sensitivity and insight.
    - Use language that builds rapport and trust within social groups.
    - Approach each interaction with a mindset of collaboration and empathy.
    """
  end
end
