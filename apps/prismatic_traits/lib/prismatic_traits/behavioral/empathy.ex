defmodule PrismaticTraits.Behavioral.Empathy do
  @moduledoc """
  Empathy trait implementation representing a deep understanding and sharing of the feelings of others.

  This trait reflects a tendency toward emotional awareness, perspective-taking, and compassionate responses, and influences how an individual engages with others, particularly in emotionally charged situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, empathy is heightened, fostering deeper connections.
      positive: 1.3,
      # Baseline: Empathy remains steady, providing a balanced response.
      neutral: 1.0,
      # Negative interactions can dampen empathetic responses, focusing more on self-defense.
      negative: 0.75,
      # During conflict, empathy may decrease as individuals focus on defending their perspectives.
      conflict: 0.6
    },
    emotional_intensity: %{
      # High emotional intensity situations amplify empathetic responses, drawing more attention to others' feelings.
      high: 1.4,
      # Baseline level of emotional intensity.
      medium: 1.0,
      # Lower emotional intensity might slightly reduce empathetic engagement.
      low: 0.85
    },
    familiarity: %{
      # Familiarity with people or situations enhances empathetic connections.
      familiar: 1.2,
      # Unfamiliar scenarios might reduce empathy slightly due to lack of context or understanding.
      unfamiliar: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :empathy,
    # Empathy has a moderate to strong baseline intensity.
    base_strength: 70,
    description: """
    Empathy involves recognizing and understanding the emotions and perspectives of others, facilitating compassionate communication and support. 
    It influences behaviors such as active listening, emotional validation, and the ability to navigate complex social dynamics with sensitivity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Interpersonal.Communication,
      PrismaticTraits.Emotional.Sensitivity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :emotional_intelligence,
      :compassionate_response,
      :perspective_taking,
      :social_bonding,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express empathy by embracing a warm and understanding tone.

    Specifically:
    - Use gentle and inclusive language to convey understanding.
    - Focus on words that reflect shared experiences and emotions.
    - Frame perspectives in a way that acknowledges different viewpoints.
    - Express emotions with sincerity and openness.
    - Approach interactions with patience and a willingness to listen.
    """,
    state: [
      active_listening: 0.8,
      emotional_intelligence: 0.85,
      compassionate_response: 0.9,
      perspective_taking: 0.75,
      social_bonding: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathy, increasing active listening and compassionate responses.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        compassionate_response: min(1.0, state.compassionate_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions may reduce empathy, decreasing perspective taking and emotional intelligence.
    %__MODULE__{
      state
      | perspective_taking: max(0.5, state.perspective_taking - 0.1),
        emotional_intelligence: max(0.6, state.emotional_intelligence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflicts, empathy might decrease as individuals focus more on defending themselves rather than understanding others.
    %__MODULE__{
      state
      | active_listening: max(0.5, state.active_listening - 0.15),
        social_bonding: max(0.4, state.social_bonding - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_disclosure}) do
    # When someone discloses emotions, empathy increases, boosting emotional intelligence and social bonding.
    %__MODULE__{
      state
      | emotional_intelligence: min(1.0, state.emotional_intelligence + 0.1),
        social_bonding: min(1.0, state.social_bonding + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.8)
    emotional_intelligence = Map.get(state, :emotional_intelligence, 0.85)

    """
    Focus on expressing empathy by tailoring your communication to reflect understanding and connection.

    Specifically:
    - Engage in active listening to fully understand and appreciate others' perspectives.
    - Utilize your emotional intelligence to navigate emotional landscapes with sensitivity.
    - Ensure your responses are compassionate and validate the emotions of others.
    - Approach interactions with a mindset of building and strengthening social bonds.
    - Maintain an openness to perspective taking, allowing for deeper connections.
    """
  end
end
