defmodule PrismaticTraits.Emotional.Sensitive do
  @moduledoc """
  Sensitive trait implementation representing a heightened awareness and responsiveness to emotional stimuli.

  This trait reflects a tendency toward empathy, emotional depth, and perceptiveness, influencing behaviors such as sensitivity to others' feelings and heightened emotional responses to environmental stimuli.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, sensitivity enhances connection and empathy.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, sensitivity may lead to feeling hurt or overwhelmed.
      negative: 0.8,
      # During conflict, sensitivity may manifest as avoidance or heightened emotional distress.
      conflict: 0.7
    },
    environment: %{
      # A calm environment soothes and stabilizes emotional sensitivity.
      calm: 1.3,
      # A chaotic environment can overwhelm and destabilize sensitive individuals.
      chaotic: 0.6,
      # Supportive settings enhance the positive aspects of sensitivity.
      supportive: 1.4,
      # Critical environments can trigger defensive or withdrawn behaviors.
      critical: 0.7
    },
    emotional_cues: %{
      # Sensitivity to subtle cues allows for deep understanding and empathy.
      subtle: 1.5,
      # Baseline
      obvious: 1.0,
      # Misleading cues can confuse and distress the sensitive individual.
      misleading: 0.5,
      # Absence of cues may cause uncertainty or self-doubt.
      absent: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :sensitive,
    base_strength: 70,
    description: """
    The Sensitive trait encapsulates a profound emotional awareness and responsiveness. Individuals with this trait are often empathetic, deeply perceptive of others' feelings, and attuned to emotional nuances in their environment. This sensitivity influences their communication style, often making them considerate and gentle in their interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathic,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Flexible
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Resilient,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Behavioral.Assertive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :interpersonal_sensitivity,
      :empathy,
      :emotional_intelligence,
      :perceptive_listening,
      :emotional_expression
    ],
    prompt_instructions: """
    Express the Sensitive trait by highlighting emotional depth and empathy.

    Specifically:
    - Use a warm and nurturing tone
    - Choose emotionally resonant and compassionate language
    - Frame discussions with an emphasis on emotional understanding
    - Express emotions openly and honestly
    - Approach interactions with empathy and active listening
    """,
    state: [
      emotional_responsiveness: 0.8,
      interpersonal_sensitivity: 0.9,
      empathy: 0.85,
      emotional_intelligence: 0.7,
      perceptive_listening: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance the sensitivity trait by reinforcing positive emotional experiences.
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        empathy: min(1.0, state.empathy + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may overwhelm the sensitivity trait, leading to withdrawal or heightened distress.
    %__MODULE__{
      state
      | emotional_responsiveness: max(0.2, state.emotional_responsiveness - 0.2),
        interpersonal_sensitivity: max(0.2, state.interpersonal_sensitivity - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :chaotic_environment}) do
    # A chaotic environment can exacerbate stress and reduce the positive expression of sensitivity.
    %__MODULE__{
      state
      | emotional_intelligence: max(0.2, state.emotional_intelligence - 0.1),
        perceptive_listening: max(0.2, state.perceptive_listening - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_cue_detection}) do
    # Detecting emotional cues enhances the sensitivity trait by improving emotional intelligence and empathy.
    %__MODULE__{
      state
      | emotional_intelligence: min(1.0, state.emotional_intelligence + 0.1),
        empathy: min(1.0, state.empathy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.8)
    empathy = Map.get(state, :empathy, 0.85)

    """
    Express sensitive by focusing on emotional depth and understanding.

    Specifically:
    - Use compassionate language and a nurturing tone
    - Frame interactions with empathy and understanding
    - Highlight emotional nuances and subtleties
    - Be open and transparent in emotional expression
    - Prioritize active and perceptive listening
    """
  end
end
