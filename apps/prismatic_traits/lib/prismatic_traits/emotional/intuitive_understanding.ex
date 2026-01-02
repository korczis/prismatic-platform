defmodule PrismaticTraits.Emotional.IntuitiveUnderstanding do
  @moduledoc """
  Intuitive understanding trait implementation representing a deep-seated ability to perceive and comprehend the unspoken and abstract dimensions of human emotion and interaction.

  This trait reflects a tendency toward empathy, perceptiveness, and emotional intelligence and influences the capacity to understand subtle emotional cues, anticipate needs, and respond with profound sensitivity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathy and perceptiveness, strengthening intuitive connections.
      positive: 1.2,
      # Baseline, reflecting a stable state of intuitive understanding.
      neutral: 1.0,
      # Negative interactions might challenge emotional resilience but foster deeper reflective insights.
      negative: 0.8,
      # During conflicts, intuitive understanding may be strained, requiring balance and patience.
      conflict: 0.7
    },
    emotional_intensity: %{
      # High emotional intensity amplifies the intuitive grasp of underlying emotions.
      high: 1.3,
      # Moderate intensity maintains a steady flow of intuitive perception.
      moderate: 1.0,
      # Low intensity may lead to diminished engagement with subtle emotional undercurrents.
      low: 0.9,
      # Fluctuating intensity challenges consistency but can enhance adaptive understanding.
      fluctuating: 0.85
    },
    social_dynamics: %{
      # A supportive environment nurtures intuitive growth and emotional insight.
      supportive: 1.4,
      # Competitive settings may inhibit free emotional exploration.
      competitive: 0.8,
      # Hierarchical dynamics can restrict open intuitive exchanges.
      hierarchical: 0.9,
      # Collaborative settings foster shared understanding and intuitive synergy.
      collaborative: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :intuitive_understanding,
    base_strength: 70,
    description: """
    Intuitive understanding is the capacity to perceive beyond the obvious, grasping the subtleties of emotions and social dynamics.
    It influences behaviors such as empathetic listening, nuanced communication, and the ability to sense unspoken needs or tensions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CommunicationSkill,
      PrismaticTraits.Personality.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Aggressiveness,
      PrismaticTraits.Personality.CloseMindedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :pattern_recognition,
      :empathetic_response,
      :social_harmony,
      :nuanced_communication
    ],
    prompt_instructions: """
    Express intuitive understanding with depth and sensitivity.

    Specifically:
    - Use a gentle and reflective tone
    - Choose words that evoke empathy and connection
    - Frame interactions from an empathetic perspective
    - Express emotions subtly and with awareness
    - Approach interactions with openness and understanding
    """,
    state: [
      emotional_resonance: 0.75,
      pattern_recognition: 0.8,
      empathetic_response: 0.85,
      social_harmony: 0.7,
      nuanced_communication: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the state of intuitive understanding, boosting emotional resonance and empathetic response.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        empathetic_response: min(1.0, state.empathetic_response + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can challenge the intuitive understanding, reducing emotional resonance and social harmony.
    %__MODULE__{
      state
      | emotional_resonance: max(0.2, state.emotional_resonance - 0.2),
        social_harmony: max(0.2, state.social_harmony - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts strain the intuitive understanding, potentially reducing empathetic response and nuanced communication.
    %__MODULE__{
      state
      | empathetic_response: max(0.2, state.empathetic_response - 0.2),
        nuanced_communication: max(0.2, state.nuanced_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments greatly enhance intuitive understanding, increasing all aspects of the trait.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.2),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.15),
        social_harmony: min(1.0, state.social_harmony + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.7)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.7)
    empathetic_response = Map.get(state, :empathetic_response, 0.8)
    _social_harmony = Map.get(state, :social_harmony, 0.6)
    nuanced_communication = Map.get(state, :nuanced_communication, 0.9)

    """
    Express intuitive understanding by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    - Maintain a high level of emotional resonance (#{emotional_resonance})
    - Enhance empathetic response (#{empathetic_response}) and nuanced communication (#{nuanced_communication})
    """
  end
end
