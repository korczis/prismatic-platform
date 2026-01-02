defmodule PrismaticTraits.Emotional.Reactive do
  @moduledoc """
  Reactive trait implementation representing a heightened sensitivity to environmental stimuli and emotional cues.

  This trait reflects a tendency toward quick emotional responses and influences how individuals perceive and react to changes in their surroundings or social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the emotional state, boosting enthusiasm and engagement.
      positive: 1.2,
      # Baseline, typical interactions that neither enhance nor detract from emotional responsiveness.
      neutral: 1.0,
      # Negative interactions lead to heightened sensitivity, potentially causing distress or withdrawal.
      negative: 0.8,
      # During conflict, this trait can manifest as heightened defensiveness or emotional volatility.
      conflict: 0.7
    },
    environment: %{
      # Calm environments elevate mood stability and emotional clarity.
      calm: 1.1,
      # Chaotic settings may trigger anxiety or overstimulation.
      chaotic: 0.9,
      # Baseline, where familiarity maintains typical emotional responses.
      familiar: 1.0,
      # Unfamiliar settings might cause unease or cautiousness.
      unfamiliar: 0.85
    },
    stress_level: %{
      # Baseline, where low stress maintains normal emotional reactivity.
      low: 1.0,
      # Moderate stress begins to strain emotional management.
      moderate: 0.9,
      # High stress significantly disrupts emotional balance and control.
      high: 0.75,
      # Crisis situations may lead to emotional overwhelm or shutdown.
      crisis: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :reactive,
    # Reflects a strong baseline intensity for emotional reactivity.
    base_strength: 70,
    description: """
    The Reactive trait represents a heightened sensitivity to emotional and environmental stimuli.
    Individuals with this trait often exhibit quick emotional responses, which may lead to rapid mood shifts and a dynamic interaction style.
    This trait influences communication by making individuals more attuned to cues and feedback from their environment, often responding with immediacy and intensity.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathetic,
      PrismaticTraits.Emotional.Intuitive,
      PrismaticTraits.Cognitive.Adaptive
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Stoic,
      PrismaticTraits.Cognitive.Logical,
      PrismaticTraits.Behavioral.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_awareness,
      :sensitivity_to_feedback,
      :mood_fluctuation,
      :interactive_dynamics,
      :response_intensity
    ],
    prompt_instructions: """
    Express the Reactive trait by emphasizing immediacy and emotional intensity.

    Specifically:
    - Use a vivid and emotive tone in communication.
    - Choose language that reflects dynamic and fluid emotional states.
    - Frame narratives from a first-person perspective to convey personal experience.
    - Allow emotional expression to be prominent and sincere.
    - Approach interactions with openness to emotional exchanges and spontaneity.
    """,
    state: [
      emotional_awareness: 0.8,
      sensitivity_to_feedback: 0.75,
      mood_fluctuation: 0.7,
      interactive_dynamics: 0.85,
      response_intensity: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional awareness and interactive dynamics, reinforcing engagement and positive mood.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        interactive_dynamics: min(1.0, state.interactive_dynamics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions diminish mood stability and increase mood fluctuation, potentially causing distress.
    %__MODULE__{
      state
      | mood_fluctuation: min(1.0, state.mood_fluctuation + 0.15),
        response_intensity: max(0.2, state.response_intensity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment stabilizes emotional awareness and reduces mood fluctuation.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.05),
        mood_fluctuation: max(0.2, state.mood_fluctuation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress levels significantly disrupt emotional balance, increasing sensitivity to feedback.
    %__MODULE__{
      state
      | sensitivity_to_feedback: min(1.0, state.sensitivity_to_feedback + 0.2),
        response_intensity: max(0.2, state.response_intensity - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.8)
    sensitivity_to_feedback = Map.get(state, :sensitivity_to_feedback, 0.75)

    """
    Express the Reactive trait by focusing on the dynamic interplay of emotions and external stimuli.

    Specifically:
    - Highlight emotional nuances with descriptive language and vivid imagery.
    - Maintain a focus on personal experiences and immediate reactions.
    - Foster an environment of emotional openness and receptivity.
    - Use language that reflects adaptability and fluidity in emotional states.
    - Emphasize the importance of understanding and interpreting emotional cues.
    """
  end
end
