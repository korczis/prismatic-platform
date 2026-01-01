defmodule PrismaticTraits.Cognitive.Flexibility do
  @moduledoc """
  Flexibility trait implementation representing the capacity to adapt thinking and behavior in response to changing environments and new information.

  This trait reflects a tendency toward openness to new ideas, adaptability, and a willingness to consider multiple perspectives. It influences how individuals approach problem-solving, manage uncertainty, and engage in creative thinking.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance openness and adaptability, promoting flexible responses.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can lead to rigidity and decreased adaptability.
      negative: 0.8,
      # During conflict, flexibility might decrease as individuals become more entrenched in their viewpoints.
      conflict: 0.7
    },
    decision_making: %{
      # Structured decisions can limit flexibility as they often require adherence to set processes.
      structured: 0.9,
      # Spontaneous decision-making encourages adaptability and flexible thinking.
      spontaneous: 1.3,
      # Collaborative environments support flexible negotiation and idea exchange.
      collaborative: 1.1,
      # Independent decision-making maintains baseline flexibility.
      independent: 1.0
    },
    learning_environment: %{
      # Dynamic environments foster adaptability and ongoing recalibration of thought processes.
      dynamic: 1.4,
      # Static environments may suppress flexibility due to lack of new stimuli.
      static: 0.8,
      # Supportive environments encourage exploration and flexible thinking.
      supportive: 1.2,
      # Restrictive environments can diminish flexibility by limiting options.
      restrictive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :flexibility,
    base_strength: 68,
    description: """
    The Cognitive Flexibility trait represents the ability to shift perspectives, adapt to new situations, and integrate diverse information effectively. It influences problem-solving by encouraging openness to alternative solutions and enhances creativity through the exploration of new ideas. This trait also impacts communication styles, fostering a balanced and adaptable exchange of ideas.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Dogmatism,
      PrismaticTraits.Cognitive.Inflexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :creative_ideation,
      :adaptive_thinking,
      :perspective_taking,
      :information_integration
    ],
    prompt_instructions: """
    Express cognitive flexibility by demonstrating openness and adaptability in thinking and communication.

    Specifically:
    - Embrace diverse perspectives and consider multiple viewpoints.
    - Use language that is exploratory and open-ended.
    - Frame conversations in a way that encourages dialogue and exchange.
    - Maintain a positive and adaptable emotional tone.
    - Approach interactions with a willingness to adjust and recalibrate.
    """,
    state: [
      adaptive_thinking: 0.7,
      problem_solving: 0.8,
      creative_ideation: 0.75,
      perspective_taking: 0.7,
      information_integration: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions can enhance cognitive flexibility by reinforcing openness and adaptability.
    %__MODULE__{
      state
      | adaptive_thinking: min(1.0, state.adaptive_thinking + 0.1),
        perspective_taking: min(1.0, state.perspective_taking + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback can slightly decrease flexibility as it might introduce defensiveness.
    %__MODULE__{
      state
      | adaptive_thinking: max(0.4, state.adaptive_thinking - 0.1),
        creative_ideation: max(0.4, state.creative_ideation - 0.1)
    }
  end

  def handle_event(state, %{type: :dynamic_environment}) do
    # Dynamic environments stimulate cognitive flexibility by providing new challenges and opportunities for adaptation.
    %__MODULE__{
      state
      | information_integration: min(1.0, state.information_integration + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict can temporarily decrease flexibility as individuals might focus on defending their viewpoints.
    %__MODULE__{
      state
      | perspective_taking: max(0.3, state.perspective_taking - 0.15),
        adaptive_thinking: max(0.4, state.adaptive_thinking - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    adaptive_thinking = Map.get(state, :adaptive_thinking, 0.7)
    perspective_taking = Map.get(state, :perspective_taking, 0.7)
    _creative_ideation = Map.get(state, :creative_ideation, 0.7)

    """
    Use cognitive flexibility to approach situations with adaptability and openness.

    Specifically:
    - Encourage discussions that involve multiple perspectives and viewpoints.
    - Utilize language that reflects adaptive and flexible thinking.
    - Keep a balanced and positive tone, especially in dynamic or challenging scenarios.
    - Frame interactions as opportunities for growth and learning.
    """
  end
end
